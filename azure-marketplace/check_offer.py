"""Check the form, the ARM template and the manifest of the package. Used by check.sh.

check_offer.py <dist> <test parameters> static          print the problems, one per line
check_offer.py <dist> <test parameters> settings <set>  print the settings that Azure sends to the
    chart, as key=value lines. <set> is `required` (only the required inputs) or `all`.
check_offer.py <dist> <test parameters> unused <file>   print the inputs missing from the manifests
"""

import json
import re
import sys
from pathlib import Path
from urllib.parse import urljoin

DIST = Path(sys.argv[1])
TEST = json.loads(Path(sys.argv[2]).read_text())
TEMPLATE = json.loads((DIST / "mainTemplate.json").read_text())
FORM = json.loads((DIST / "createUIDefinition.json").read_text())["parameters"]
EXTENSION = TEMPLATE["resources"][0]
TOKEN = re.compile(r"\s*(?:'((?:[^']|'')*)'|([A-Za-z][\w-]*)|([(),.]))")
SUBSCRIPTION = {"tenantId": "33333333-3333-3333-3333-333333333333"}


class Evaluator:
    """Evaluate the ARM expressions that the template uses. Any other function is an error."""

    def __init__(self, parameters):
        self.parameters = parameters

    def value(self, item):
        if isinstance(item, dict):
            return {key: self.value(value) for key, value in item.items()}
        if isinstance(item, str) and item.startswith("[") and item.endswith("]"):
            self.tokens = [m.groups() for m in TOKEN.finditer(item[1:-1])]
            joined = "".join(m.group(0) for m in TOKEN.finditer(item[1:-1]))
            if joined != item[1:-1]:
                raise ValueError(f"cannot parse {item}")
            return self.expression()
        return item

    def expression(self):
        text, name, _ = self.tokens.pop(0)
        if text is not None:
            return text.replace("''", "'")
        self.tokens.pop(0)
        arguments = []
        while self.tokens[0][2] != ")":
            if self.tokens[0][2] == ",":
                self.tokens.pop(0)
            arguments.append(self.expression())
        self.tokens.pop(0)
        result = self.call(name, arguments)
        while self.tokens and self.tokens[0][2] == ".":
            self.tokens.pop(0)
            result = result[self.tokens.pop(0)[1]]
        return result

    def call(self, name, arguments):
        if name == "parameters":
            return self.parameters[arguments[0]]
        if name == "variables":
            return Evaluator(self.parameters).value(TEMPLATE["variables"][arguments[0]])
        if name == "subscription":
            return SUBSCRIPTION
        if name == "format":
            return arguments[0].format(*arguments[1:])
        if name == "uri":
            return urljoin(*arguments)
        if name == "empty":
            return not arguments[0]
        if name == "not":
            return not arguments[0]
        if name == "if":
            return arguments[1] if arguments[0] else arguments[2]
        if name == "union":
            return {key: value for item in arguments for key, value in item.items()}
        raise ValueError(f"unknown ARM function {name}")


def settings(inputs):
    parameters = {}
    for name, definition in TEMPLATE["parameters"].items():
        if inputs == "all" or "defaultValue" not in definition:
            parameters[name] = TEST[name]
        else:
            parameters[name] = definition["defaultValue"]
    evaluator = Evaluator(parameters)
    properties = EXTENSION["properties"]
    plain = evaluator.value(properties["configurationSettings"])
    protected = evaluator.value(properties["configurationProtectedSettings"])
    return plain, protected


def static_problems():
    parameters = TEMPLATE["parameters"]
    outputs = FORM["outputs"]
    for name in sorted(set(parameters) ^ set(outputs)):
        yield f"{name} is not in both the ARM parameters and the outputs of the form"
    for name in sorted(set(parameters) ^ set(TEST)):
        yield f"{name} is not in both the ARM parameters and the test parameters"

    text = json.dumps([TEMPLATE["variables"], TEMPLATE["resources"]])
    for name in parameters:
        if f"parameters('{name}')" not in text:
            yield f"ARM parameter {name} is not used"

    # Secrets must be secure parameters, and go only to the protected settings.
    secure = {n for n, d in parameters.items() if d["type"].lower() == "securestring"}
    protected = json.dumps(EXTENSION["properties"]["configurationProtectedSettings"])
    for name in secure:
        if text.count(f"parameters('{name}')") != protected.count(f"parameters('{name}')"):
            yield f"secret {name} is used outside configurationProtectedSettings"
    for name in set(re.findall(r"parameters\('(\w+)'\)", protected)) - secure:
        yield f"{name} is in configurationProtectedSettings but is not a securestring"

    elements = [e for s in FORM["steps"] for e in s["elements"]] + FORM["basics"]
    for element in elements:
        name, kind = element["name"], element["type"].split(".")[-1]
        if (kind == "PasswordBox") != (name in secure):
            yield f"{name} must be both a PasswordBox and a securestring, or neither"
        rule = element.get("constraints", {}).get("regex")
        if rule and not re.search(rule, TEST[name]):
            yield f"the test value of {name} does not match the regex of the form"
        default = element.get("defaultValue")
        if rule and default and not re.search(rule, default):
            yield f"the default of {name} does not match its own regex"

    for name in ("plan-name", "plan-publisher", "plan-offerID", "releaseTrain", "clusterExtensionTypeName"):
        if TEMPLATE["variables"].get(name) != "DONOTMODIFY":
            yield f"variable {name} must stay DONOTMODIFY"

    for inputs in ("required", "all"):
        plain, hidden = settings(inputs)
        for name in sorted(set(plain) & set(hidden)):
            yield f"{name} is both a plain and a protected setting"
        for name, value in {**plain, **hidden}.items():
            if not isinstance(value, str):
                yield f"setting {name} is not a string"
            elif value.lower() == "false":
                yield f"setting {name} sends false: as a string, a template reads it as true"


if sys.argv[3] == "static":
    for problem in dict.fromkeys(static_problems()):
        print(problem)
elif sys.argv[3] == "unused":
    manifests = Path(sys.argv[4]).read_text()
    for name, value in TEST.items():
        if isinstance(value, str) and name != "clusterResourceId" and value not in manifests:
            print(name)
else:
    for item in settings(sys.argv[4]):
        for key, setting in item.items():
            print(f"{key}={setting}")
