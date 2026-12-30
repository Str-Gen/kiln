"""Swap clock fields and mark an optional time zone."""
from datastructures import ByteRegex


def main() raises:
    var rx = ByteRegex("([0-9]+):([0-9]+)(Z)?")
    var output = rx.replace_groups("09:30Z 22:15", "$2 past $1 [$3]")
    print(String(unsafe_from_utf8=output))
