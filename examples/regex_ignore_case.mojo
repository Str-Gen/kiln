"""Match without changing the original spelling in captures."""

from datastructures import ByteRegex


def main() raises:
    var tag = ByteRegex("\\b(warn)\\b", ignore_case=True)
    var result = tag.replace_groups("WARN warn Warning", "[$1]")
    print(String(unsafe_from_utf8=Span(result)))
