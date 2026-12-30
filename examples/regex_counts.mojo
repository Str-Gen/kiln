"""Capture the last repeated group within a bounded compiled program."""

from datastructures import ByteRegex


def main() raises:
    var code = ByteRegex(
        "([a-z]{2}){2,3}-\\d{3}", ignore_case=True, state_limit=64
    )
    var text = code.replace_groups("aBCd-123 eFGhij-456", "$1")
    print(String(unsafe_from_utf8=Span(text)))
