#!/usr/bin/env bash
# Check the package built by build.sh. See README.md.
set -uo pipefail

usage() {
	echo "Usage: $0 [--skip-registry] [--cpa]"
	echo "  --skip-registry  Do not check that the images exist in their registry."
	echo "  --cpa            Also run the verification of Microsoft's packaging tool, with docker."
	exit "${1:-1}"
}

skip_registry=false
cpa=false
for arg in "$@"; do
	case "$arg" in
	--skip-registry) skip_registry=true ;;
	--cpa) cpa=true ;;
	-h | --help) usage 0 ;;
	*) usage ;;
	esac
done

here="$(cd "$(dirname "$0")" && pwd)"
chart="$here/dist/nebuly-platform"
[ -f "$chart/Chart.yaml" ] || {
	echo "ERROR: $chart not found, run build.sh first" >&2
	exit 1
}
tmp="$(mktemp -d)"
trap 'rm -rf "${tmp:?}"' EXIT
failures=0

# Print the result of a check. It fails when there is any problem to list.
result() {
	if [ -z "$2" ]; then
		echo "ok    $1"
	else
		echo "FAIL  $1"
		while IFS= read -r line; do echo "        $line"; done <<<"$2"
		failures=$((failures + 1))
	fi
}

# Helm without network access: a dead proxy and empty repositories and caches.
offline_helm() {
	env HTTP_PROXY=http://127.0.0.1:9 HTTPS_PROXY=http://127.0.0.1:9 NO_PROXY="" \
		http_proxy=http://127.0.0.1:9 https_proxy=http://127.0.0.1:9 no_proxy="" \
		HELM_CACHE_HOME="$tmp/helm/cache" HELM_CONFIG_HOME="$tmp/helm/config" \
		HELM_DATA_HOME="$tmp/helm/data" helm "$@"
}

# Images of a manifest: every `image` field, custom resources included, and the variables that
# hold images, as `<image>` or as lines of `<version>=<image>`.
images_of() {
	yq -N '.. | select(tag == "!!map" and has("image")) | .image | select(tag == "!!str")' "$1"
	yq -N '.. | select(tag == "!!map" and has("name") and has("value")) |
		select(.name | test("IMAGE|BUILDER")) | .value' "$1" | sed -E 's/^[0-9.]+=//' | grep -v '^$'
}

# Print why an image cannot be used on linux/amd64, or nothing when it can. The verbose output has
# the platform of single-platform images, but it costs one request for each platform.
amd64_problem() {
	local output
	output="$(docker manifest inspect "$1" 2>&1)" || {
		echo "$1: $(tail -n 1 <<<"$output")"
		return
	}
	grep -q '"manifests"' <<<"$output" || output="$(docker manifest inspect -v "$1" 2>&1)"
	output="$(tr -d '[:space:]' <<<"$output")"
	grep -qE '"architecture":"amd64","os":"linux"' <<<"$output" || echo "$1: not available"
}

values="$chart/values.yaml"
yq '.global.azure.images[] | .registry + "/" + .image + ":" + .tag' "$values" | sort >"$tmp/listed"

# 1. No archives
result "no .tgz in the package" "$(find "$here/dist" -name '*.tgz')"
result "no macOS metadata files" "$(find "$here/dist" -name '._*' -o -name .DS_Store)"

# 2. Lint and render, offline
for set in default all-on; do
	args=()
	[ "$set" = default ] || args=(-f "$here/all-on-values.yaml")
	output="$(offline_helm lint --strict "$chart" ${args[@]+"${args[@]}"} 2>&1)" && output=""
	result "helm lint, offline ($set values)" "$output"
	output="$(offline_helm template nebuly "$chart" ${args[@]+"${args[@]}"} 2>&1 >"$tmp/$set.yaml")" && output=""
	[ -s "$tmp/$set.yaml" ] || output="nothing rendered. $output"
	result "helm template, offline ($set values)" "$output"
done

# 3. Every image comes from global.azure.images
yq '{"global": {"azure": {"images": .global.azure.images}}} |
	.global.azure.images[].registry = "sentinel.invalid"' "$values" >"$tmp/sentinel-values.yaml"
offline_helm template nebuly "$chart" -f "$here/all-on-values.yaml" -f "$tmp/sentinel-values.yaml" >"$tmp/sentinel.yaml"
images_of "$tmp/sentinel.yaml" | sort -u >"$tmp/sentinel-images"
problems="$(grep -v '^sentinel\.invalid/' "$tmp/sentinel-images")"
[ -s "$tmp/sentinel-images" ] || problems="no image found in the manifests"
result "every image follows global.azure.images" "$problems"

# Images anywhere else in the manifests, such as text in a ConfigMap. Top-level comments are ignored.
result "no other image in the text of the manifests" "$(grep -nE \
	'(docker\.io|quay\.io|ghcr\.io|gcr\.io|registry\.k8s\.io|mcr\.microsoft\.com|public\.ecr\.aws|access\.redhat\.com)/|(^|[^a-z0-9./-])(altinity|bitnami|clickhouse|strimzi|grafana|otel)/[a-z0-9-]+:[A-Za-z0-9]' \
	"$tmp/sentinel.yaml" | grep -vE '^[0-9]+:#' | cut -c1-200)"

# Templates that an offline render does not reach, such as the migrations of an upgrade.
result "every template reads its image from global.azure.images" "$(cd "$chart" &&
	grep -rnE '^[^#]*\bimage:' templates charts/*/templates |
	grep -vE 'include "(nebuly-platform\.image|preUpgrade\.(backend|worker)Image)"|\.Values\.global\.azure\.images\.')"

# 4. Pinned tags
result "no latest, empty or unversioned tag" "$(
	yq '.global.azure.images | to_entries | .[] | select((.value.tag // "") | test("[0-9]") | not) | .key' "$values"
	{ images_of "$tmp/default.yaml" && images_of "$tmp/all-on.yaml"; } | grep -E ':(latest)?$|^[^:]*$'
)"

# 5. No unused entry, and every image exists for linux/amd64
sed 's/^sentinel\.invalid\///' "$tmp/sentinel-images" | sort -u >"$tmp/used"
result "every entry of global.azure.images is used" "$(sed -E 's/.*\///' "$tmp/listed" | sort -u | comm -23 - "$tmp/used")"

if [ "$skip_registry" = true ]; then
	echo "skip  every image exists for linux/amd64"
else
	export -f amd64_problem
	# shellcheck disable=SC2016 # $1 is for the inner shell
	missing="$(xargs -P 8 -I{} bash -c 'amd64_problem "$1"' _ {} <"$tmp/listed")"
	result "every image exists for linux/amd64" "$missing"
fi

# 6. The form, the ARM template and the chart match
offer() { python3 -I "$here/check_offer.py" "$here/dist" "$here/offer-test-parameters.json" "$@"; }
problems="$(offer static 2>&1)"
result "the form, the ARM template and the manifest are consistent" "$problems"
for set in required all; do
	# Azure sends every setting as a string, and Helm may convert it or not. Both must give the
	# same manifests. The random JWT key is left out of the comparison.
	for flag in --set --set-string; do
		args=()
		while IFS= read -r setting; do args+=("$flag" "$setting"); done < <(offer settings "$set")
		offline_helm template nebuly "$chart" --namespace nebuly "${args[@]}" 2>"$tmp/error" |
			grep -v '^  jwt-key: ' >"$tmp/offer-$set$flag.yaml"
	done
	problems="$(cat "$tmp/error")"
	[ -s "$tmp/offer-$set--set.yaml" ] || problems="nothing rendered. $problems"
	result "the chart renders with the settings of the form ($set)" "$problems"
	result "settings sent as strings give the same manifests ($set)" \
		"$(diff "$tmp/offer-$set--set.yaml" "$tmp/offer-$set--set-string.yaml")"
	result "the form replaces every placeholder ($set)" \
		"$(grep -nE 'placeholder|example\.com|chart-example' "$tmp/offer-$set--set.yaml" | grep -vE '^[0-9]+: *(#|description:)')"
done

result "every input of the form reaches the manifests" "$(offer unused "$tmp/offer-all--set.yaml" 2>&1)"

# 7. Microsoft's packaging tool. Only `verify`, which builds and uploads nothing.
if [ "$cpa" = true ]; then
	# The variable avoids a crash of the ARM template tests under emulation, on ARM machines.
	docker run --rm --platform linux/amd64 -e DOTNET_EnableWriteXorExecute=0 \
		-v "$here/dist":/data:ro \
		--entrypoint /bin/bash mcr.microsoft.com/container-package-app:latest \
		-c 'cp -R /data /tmp/bundle && cd /tmp/bundle && cpa verify --telemetryOptOut' \
		>"$tmp/cpa" 2>&1 </dev/null
	status=$?
	problems=""
	# It can report success even when the ARM template tests crash.
	if [ "$status" -ne 0 ] || ! grep -q VerifySuccessful "$tmp/cpa" || grep -q 'exited with code' "$tmp/cpa"; then
		problems="$(cat "$tmp/cpa")"
	fi
	result "cpa verify" "$problems"
fi

echo
if [ "$failures" -gt 0 ]; then
	echo "$failures check(s) failed"
	exit 1
fi
echo "All checks passed. Images in the package:"
cat "$tmp/listed"
