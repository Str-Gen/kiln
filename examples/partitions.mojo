"""Read cuts and paths in original sequence coordinates."""

from datastructures import (
    palindrome_partition,
    squared_error_partition,
)


def main() raises:
    var readings: List[Float64] = [1, 2, 1, 7, 9]
    var fit = squared_error_partition(readings, 2)
    print(fit.ends, fit.error)
    var text = String("racecarlevel")
    print(palindrome_partition(StringSpan(text).as_bytes()))  # [7,12]
