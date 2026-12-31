#!/usr/bin/env bash
# Build the Azure package of nebuly-platform in dist/. See README.md.
set -euo pipefail

usage() {
	echo "Usage: $0 [--version <#.#.#>] [--registry <server>[/<path>]]"
	echo "  --version   Version of the package. Every package sent to Microsoft needs a new one."
	echo "  --registry  Registry of the package and of all the images, instead of the public ones."
	exit "${1:-1}"
}

registry=""
package_version=""
while [ $# -gt 0 ]; do
	case "$1" in
	--registry)
		[ $# -ge 2 ] || usage
		registry="${2%/}"
		shift 2
		;;
	--version)
		[ $# -ge 2 ] || usage
		package_version="$2"
		shift 2
		;;
	-h | --help) usage 0 ;;
	*) usage ;;
	esac
done

here="$(cd "$(dirname "$0")" && pwd)"
repo="$(dirname "$here")"
dist="$here/dist"
chart="$dist/nebuly-platform"

# Subcharts in the package: name, version and checksum of the vendored archive. The patches are
# written for these versions.
vendored="
strimzi-kafka-operator 0.45.1 beec7586292b30fc446796801393fb9ac8db75b1bd4a5c1484964708b9e270f2
altinity-clickhouse-operator 0.27.3 614756ea8d395b205d6585209b0ef0a9d25d7cdbb9f0998bffd1c33c9e244d6d
"
# Subcharts left out.
removed="loki opentelemetry-collector bootstrap-aws bootstrap-azure bootstrap-gcp"

fail() {
	echo "ERROR: $*" >&2
	exit 1
}

sha256() {
	if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1
}

if [ -n "$package_version" ] && ! [[ "$package_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
	fail "the version must be #.#.#"
fi

for tool in git helm patch tar yq; do
	command -v "$tool" >/dev/null || fail "$tool is not installed"
done

rm -rf "${here:?}/dist"
mkdir -p "$dist"

# Without this, tar on macOS adds `._*` files, which the marketplace rejects.
export COPYFILE_DISABLE=1

# Copy only tracked files, so that local values files and secrets never end up in the package.
(cd "$repo" && git ls-files -z -- nebuly-platform \
	':!nebuly-platform/charts' ':!nebuly-platform/ci' ':!nebuly-platform/tests' \
	':!nebuly-platform/Makefile' ':!nebuly-platform/README.md*' ':!nebuly-platform/CHANGELOG.md' \
	':!nebuly-platform/Chart.lock' ':!nebuly-platform/values-gke-autopilot.yaml' |
	tar --null -T - -cf -) | tar -xf - -C "$dist"
cp "$repo/LICENSE.md" "$repo/NOTICE.md" "$chart/"

cp "$here/templates/"* "$chart/templates/"
cp "$here/offer/"* "$dist/"
if [ -n "$package_version" ]; then
	VALUE="$package_version" yq -i '.version = strenv(VALUE)' "$dist/manifest.yaml"
fi
if [ -n "$registry" ]; then
	VALUE="${registry%%/*}" yq -i '.registryServer = strenv(VALUE)' "$dist/manifest.yaml"
fi

# extraObjects can add images that are not in the package.
rm "$chart/templates/extra-objects.yaml"

# Subcharts
expected="$removed"
while read -r name version checksum; do
	[ -n "$name" ] || continue
	expected="$expected $name"
	archive="$repo/nebuly-platform/charts/$name-$version.tgz"
	[ -f "$archive" ] || fail "$archive not found: update the version and the patch of $name"
	[ "$(sha256 "$archive")" = "$checksum" ] || fail "$archive does not match its checksum"
	mkdir -p "$chart/charts"
	tar -xzf "$archive" -C "$chart/charts"
	cp "$here/licenses/$name/"* "$chart/charts/$name/"
	VERSION="$version" yq -i "(.dependencies[] | select(.name == \"$name\")).version = strenv(VERSION)" "$chart/Chart.yaml"
done <<<"$vendored"
for name in $(yq '.dependencies[].name' "$repo/nebuly-platform/Chart.yaml"); do
	case " $expected " in
	*" $name "*) ;;
	*) fail "subchart $name is neither packaged nor removed: add it to one of the lists in $0" ;;
	esac
done
for name in $removed; do
	yq -i "del(.dependencies[] | select(.name == \"$name\"))" "$chart/Chart.yaml"
done
yq -i '.dependencies[].repository = ""' "$chart/Chart.yaml"

# No fuzz: a patch must match its lines exactly.
for file in "$here"/patches/*.patch; do
	patch -d "$chart" -p1 -F0 -N -s <"$file" || fail "$(basename "$file") does not apply"
done
leftovers="$(find "$chart" -name '*.orig' -o -name '*.rej')"
[ -z "$leftovers" ] || fail "a patch does not match its lines exactly: $leftovers"

# Values
source_values="$repo/nebuly-platform/values.yaml"
values="$chart/values.yaml"
yq -i '
  .loki = {"enabled": false} | .collector = {"enabled": false} |
  .bootstrap-aws = {"enabled": false} | .bootstrap-azure = {"enabled": false} |
  .bootstrap-gcp = {"enabled": false} | del(.extraObjects)
' "$values"
yq -i eval-all 'select(fileIndex == 0) * select(fileIndex == 1)' "$values" "$here/values.yaml"

# The images are set only in global.azure.images. `image.pullPolicy` is still read.
yq -i '(.. | select(tag == "!!map" and has("repository") and has("tag"))) |= del(.repository, .tag)' "$values"
clickhouse_values="$chart/charts/altinity-clickhouse-operator/values.yaml"
yq -i '
  (.. | select(tag == "!!map" and has("repository") and has("tag"))) |= del(.registry, .repository, .tag) |
  del(.configs.templatesdFiles["001-templates.json.example"])
' "$clickhouse_values"
yq -i '
  del(.defaultImageRegistry, .defaultImageRepository, .defaultImageTag) |
  (.. | select(tag == "!!map" and has("image")).image) |=
    del(.registry, .repository, .name, .tag, .tagPrefix, .digest)
' "$chart/charts/strimzi-kafka-operator/values.yaml"

for key in $(yq 'keys | .[]' "$here/images.yaml"); do
	from="$(yq ".$key.from // \"\"" "$here/images.yaml")"
	repository="$(yq ".$key.repository // \"\"" "$here/images.yaml")"
	tag="$(yq ".$key.tag // \"\"" "$here/images.yaml")"
	if [ -n "$from" ]; then
		repository="$(yq ".$from.repository // \"\"" "$source_values")"
		[ -n "$tag" ] || tag="$(yq ".$from.tag // \"\"" "$source_values")"
	fi
	if [ -z "$repository" ] || [ -z "$tag" ]; then fail "image $key has no repository or tag"; fi
	[ "$tag" != latest ] || fail "image $key uses the latest tag"
	# Docker Hub short names.
	case "$repository" in
	*.*/*) ;;
	*/*) repository="docker.io/$repository" ;;
	*) repository="docker.io/library/$repository" ;;
	esac
	REGISTRY="${registry:-${repository%/*}}" IMAGE="${repository##*/}" TAG="$tag" yq -i "
    .global.azure.images.$key.registry = strenv(REGISTRY) |
    .global.azure.images.$key.image = strenv(IMAGE) |
    .global.azure.images.$key.tag = strenv(TAG)
  " "$values"
done
yq -i '.global.azure.images style=""' "$values"
[ "$(yq '.global.azure.images.ingestionWorker.tag' "$values")" = "$(yq '.global.azure.images.inference.tag' "$values")" ] ||
	fail "ingestionWorker and inference must use the same tag"

helm template nebuly "$chart" >/dev/null || fail "the package does not render with its default values"
echo "Built $chart"
yq '.global.azure.images[] | .registry + "/" + .image + ":" + .tag' "$values"
