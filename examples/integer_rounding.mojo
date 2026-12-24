"""Choose a rounding rule at compile time for a batch of measurements."""

from datastructures import (
    checked_cast_many,
    cast_lanes,
    RoundDown,
    RoundEven,
    RoundUp,
)


def main() raises:
    var mm: List[Float64] = [-1.25, 1.5, 2.5, 3.75, 4]
    print(checked_cast_many[.int16, 4, RoundEven](mm))
    print(checked_cast_many[.int16, 4, RoundDown](mm))
    var estimates = SIMD[.float32, 4](-1.25, -0.5, 254.5, 255.25)
    var r = cast_lanes[.uint8, RoundUp](estimates)
    print(r.values, r.below, r.above)
