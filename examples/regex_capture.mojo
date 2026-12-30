"""Extract the two fields of a complete byte expression."""
from datastructures import ByteRegex


def main() raises:
    var expr = ByteRegex("([a-z]+):([0-9]+)")
    var result = expr.capture_full("rack:102")
    if result:
        for i in range(result.value().group_count() + 1):
            print(i, result.value().group(i).value())
