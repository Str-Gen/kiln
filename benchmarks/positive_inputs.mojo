"""Moderate, tail, transition and wide-scale positive law fixtures."""
from std.math import exp, ldexp
from law_inputs import LawInputs


def positive_inputs(m: Int, g: Int, n: Int) -> LawInputs:
    var a = Float64(2.5)
    var b = Float64(1.75)
    if g == 1:
        a = 0.375
        b = 3
    elif g == 2:
        a = 1
        b = 0.125
    elif g == 3:
        a = 12.5
        b = 0.75
    elif g == 4:
        a = 0.625
        b = 8
    elif g == 5:
        a = 0.25
        b = 1e120
    elif g == 6:
        a = 1.5
        b = 1e-120
    elif g == 7:
        a = 1024 if m == 1 else 48.0
        b = 1.25
    if m >= 3:
        a = Float64(g - 3) / 4
        b = Float64(2 + g) / 5
    var d = LawInputs(m, g, n, a, b)
    for i in range(n):
        var u = Float64(1 + (139 * i + 17 * g + 97) % 1027) / 1028
        var p = Float64(1 + (223 * i + 23 * g + 53) % 1027) / 1028
        var x: Float64
        if m == 0:
            x = u * 12 / a
        elif m == 1:
            x = b * a * (0.01 + u * 3)
        elif m == 2:
            x = b * (0.001 + u * 2)
        else:
            x = exp(a + (u * 12 - 6) * b)
        if g == 4:
            p = ldexp(p, Int32(-(i * 37 % 1000)))
            if m == 0:
                x = u * 740 / a
            elif m == 1:
                x = u * 740 * b
            elif m == 2:
                x = u * 32000 * b
            else:
                x = exp(a + (u * 77 - 38.5) * b)
        elif g == 5 or g == 6:
            p = ldexp(p, Int32(-(i * 29 % 350)))
            if m < 3:
                x = ldexp(x, Int32(-(i * 79 % 550)))
        elif g == 7:
            if m == 1:
                x = b * (a + 400 * (u - 0.5))
            elif m == 2:
                x = b * (1 + (u - 0.5) * 0.25)
        if m == 4:
            x = a + (u - 0.5) * b * Float64(77 if g == 4 else 12)
        d.x[i + 1] = x
        d.p[i + 1] = p
    return d^
