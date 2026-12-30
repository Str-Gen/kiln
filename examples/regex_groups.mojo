"""Map capture numbers back to byte positions in the pattern."""
from datastructures import ByteRegex


def main() raises:
    var pattern = ByteRegex("([a-z]+)(:([0-9]+))?")
    for i in range(1, pattern.group_count() + 1):
        var info = pattern.group_info(i)
        print(i, info.parent, info.pattern.start, info.pattern.stop)
