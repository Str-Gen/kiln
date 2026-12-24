"""Find and cap outliers in a sample window."""

from datastructures import (
    clamp_range,
    clamped_range,
    first_unclamped,
    is_clamped,
)


def main() raises:
    var readings: List[Int16] = [14, 33, 75, 120, -9]
    var lo = Int16(0)
    var hi = Int16(100)
    print(first_unclamped[4](readings, lo, hi))
    print(clamped_range[4](readings, lo, hi))
    clamp_range(readings, lo, hi)
    print(is_clamped(readings[3], lo, hi))
