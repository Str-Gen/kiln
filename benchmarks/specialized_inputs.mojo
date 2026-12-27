"""Shifted points on reciprocal, mixture and angular coordinates."""
from std.math import ldexp
from law_inputs import LawInputs


def specialized_inputs(m: Int, g: Int, n: Int) -> LawInputs:
    var scales: List[Float64] = [1.25, 3, 0.25, 0.625, 0.5, 1e-105, 1e105, 2]
    var shapes: List[Float64] = [2.5, 0.75, 1, 0.125, 0.03125, 0.25, 2.25, 40]
    var ratios: List[Float64] = [1.5, 0.25, 1, 5, 1e-8, 2, 0.5, 32]
    var angles: List[Float64] = [0, 0.5, -2, 4, -0.75, 0.25, -2.5, 1]
    var concentrations: List[Float64] = [
        1.5,
        0,
        0.125,
        9.5,
        0.0001,
        160,
        1500,
        32,
    ]
    var s = scales[g]
    var a = shapes[g]
    var b = s
    var c = s * 4
    if m == 1:
        a = s
        b = s * ratios[g]
    elif m == 2:
        a = s * ratios[g]
    elif m == 3:
        a = angles[g]
        b = concentrations[g]
    var d = LawInputs(m, g, n, a, b, c)
    for i in range(n):
        var u = Float64(1 + (139 * i + 17 * g + 97) % 1027) / 1028
        var p = Float64(1 + (223 * i + 23 * g + 53) % 1027) / 1028
        var stress = 4 <= g < 7
        if stress:
            p = ldexp(p, -Int32(i * 37 % 1000))
        var x = s * (0.05 + 4 * u) / a
        if m == 0 and stress:
            x = ldexp(s, Int32((i * 37 % 640) - 12))
        elif m == 1:
            x = s * (0.05 + 4 * u)
            if stress:
                x = ldexp(s, Int32((i * 37 % 92) - 40))
        elif m == 2:
            x = (0.01 + 5 * u) / s
            if stress:
                x = (750 * u) / min(a, b)
        elif m == 3:
            x = a + 6.28 * (u - 0.5)
        d.x[i + 1] = x
        d.p[i + 1] = p
    return d^
