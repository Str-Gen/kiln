"""Compare reordered members and numbers without binary rounding."""

from datastructures import JSONDocument, json_equal


def main() raises:
    var a = JSONDocument('{"x":1e9999,"n":[0,1]}'.as_bytes())
    var b = JSONDocument('{"n":[-0,1.00],"x":10e9998}'.as_bytes())
    print(json_equal(a, b))
