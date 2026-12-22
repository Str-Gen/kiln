"""Read cuts and paths in original sequence coordinates."""

from datastructures import (
    minimum_jump_path,
    longest_palindromic_substring,
    palindrome_partition,
    squared_error_partition,
)


def main() raises:
    var readings: List[Float64] = [1, 2, 1, 7, 9]
    var fit = squared_error_partition(readings, 2)
    print(fit.ends, fit.error)
    var text = String("racecarlevel")
    print(palindrome_partition(StringSpan(text).as_bytes()))  # [7,12]
    var (lo, hi) = longest_palindromic_substring(StringSpan(text).as_bytes())
    print(lo, hi)  # [0,7)
    var jumps: List[Int] = [2, 3, 1, 1, 0]
    var route = minimum_jump_path(jumps)
    if route:
        print(route.value())  # [0,1,4]
