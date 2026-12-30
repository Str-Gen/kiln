"""Keep grouping for alternatives without consuming capture numbers."""

from datastructures import ByteRegex


def main() raises:
    var expr = ByteRegex("(?:warn|info): (.+)")
    var output = expr.replace_groups("info: ready", "$1")
    print(String(unsafe_from_utf8=Span(output)))
