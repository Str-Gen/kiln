"""Draw a direction in 3D, then a point on a higher-dimensional sphere."""

from std.sys import simd_width_of
from datastructures import MT19937, sample_unit_sphere


def main():
    var engine = MT19937(1)
    var direction = sample_unit_sphere[3](engine)
    print("Direction", direction[0], direction[1], direction[2])

    comptime width = simd_width_of[Float64]()
    var point = sample_unit_sphere[17, width](engine)
    var norm_squared = Float64(0)
    for x in point:
        norm_squared += x * x
    print("Squared length", norm_squared)
