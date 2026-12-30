from datastructures import float_cast_lanes, checked_float_cast_many


def main() raises:
    var values = SIMD[.float64, 4](1.25, 65505, 0.1, -70000)
    var active = SIMD[.bool, 4](True, True, True, False)
    var lanes = float_cast_lanes[.float16, .saturating](values, active)
    print(lanes.values)
    print(lanes.above, lanes.inexact)
    print(lanes.errors())
    var samples: List[Float64] = [0, 1.25, -8, 3.5, 65504, -0.0]
    print(checked_float_cast_many[.float16, 4, .exact](samples[1:]))
