"""Read cuts and paths in original sequence coordinates."""

from datastructures import (
    squared_error_partition,
)


def main() raises:
    var readings: List[Float64] = [1, 2, 1, 7, 9]
    var fit = squared_error_partition(readings, 2)
    print(fit.ends, fit.error)
