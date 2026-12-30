"""A missing part and an empty part have different capture results."""
from datastructures import ByteRegex


def main() raises:
    var expr = ByteRegex("([a-z]+)(:([0-9]*))?")
    for hit in expr.capture_all("node:8 leaf empty:"):
        var digits = hit.group(3)
        if digits:
            print(hit.whole(), digits.value())
        else:
            print(hit.whole(), "absent")
