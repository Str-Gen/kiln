"""Deterministic real wave panels, including turning regions and tails."""

from std.math import ldexp


@fieldwise_init
struct WaveDomain(ImplicitlyCopyable):
    var order: Float64
    var lower: Float64
    var upper: Float64
    var logarithmic: Bool

    def point(self, i: Int, g: Int) -> Float64:
        var j = (313 * i + 97 * g + 53) % 513
        if self.logarithmic:
            var e = (
                Int(self.lower) + (Int(self.upper) - Int(self.lower)) * j // 512
            )
            return ldexp(Float64(1), Int32(e))
        return self.lower + (self.upper - self.lower) * (Float64(j) / 512)


def cylinder_domain(g: Int) -> WaveDomain:
    var fields: Array[WaveDomain, 31] = [
        WaveDomain(0, 0.015625, 2, False),
        WaveDomain(0.25, 2, 24, False),
        WaveDomain(-0.5, 24, 128, False),
        WaveDomain(1, 1e-10, 32, False),
        WaveDomain(5.125, 0.125, 65, False),
        WaveDomain(12.25, 2.25, 6, False),
        WaveDomain(24.375, 20, 51, False),
        WaveDomain(127, 105, 154.5, False),
        WaveDomain(192.5, 178, 212, False),
        WaveDomain(512, 240, 790, False),
        WaveDomain(1024, 710, 1125, False),
        WaveDomain(0, -940, -1, True),
        WaveDomain(0.5, -640, -1, True),
        WaveDomain(-0.125, -804, -2, True),
        WaveDomain(-3.0000000000000004, 0.0625, 32.0625, False),
        WaveDomain(-3.25, 1.5, 41, False),
        WaveDomain(-13.5, 1.4375, 55, False),
        WaveDomain(1.9999999999999998, 0.25, 44, False),
        WaveDomain(1e-10, 0.001, 2.001, False),
        WaveDomain(-1e-12, 1, 6, False),
        WaveDomain(0.49999999999999994, 0.012, 29.9, False),
        WaveDomain(-6.625, 48, 700, False),
        WaveDomain(0.375, 679, 713, False),
        WaveDomain(63.5, 0.001, 18.001, False),
        WaveDomain(1023.875, 870, 1091, False),
        WaveDomain(37, 32, 49, False),
        WaveDomain(5.5, 23, 25, False),
        WaveDomain(-0.5, -600, -1, True),
        WaveDomain(-0.49999999999999994, -600, -1, True),
        WaveDomain(-192.125, 102, 210, False),
        WaveDomain(10, 56, 66, False),
    ]
    return fields[g]


def airy_domain(g: Int) -> WaveDomain:
    var fields: Array[WaveDomain, 10] = [
        WaveDomain(0, -2, 2, False),
        WaveDomain(0, 2, 11, False),
        WaveDomain(0, -11, -2, False),
        WaveDomain(0, -128, -11, False),
        WaveDomain(0, 11, 104, False),
        WaveDomain(0, -100000000, -1000, False),
        WaveDomain(0, -68719476735, -10000000000, False),
        WaveDomain(0, -5, 5, False),
        WaveDomain(0, -50, 50, False),
        WaveDomain(0, -68719476736, -68719476735, False),
    ]
    return fields[g]
