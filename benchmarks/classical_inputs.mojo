"""Degrees of freedom, scales and probability fixtures for classical laws."""
from std.math import ldexp
from law_inputs import LawInputs


def classical_inputs(m: Int, g: Int, n: Int) -> LawInputs:
    var a = Float64(5)
    var b = Float64(7)
    var c = Float64(1.25)
    if g == 1:
        a = 0.75
        b = 1.5
        c = 0.375
    elif g == 2:
        a = 1
        b = 1
        c = 1
    elif g == 3:
        a = 30.5
        b = 67
        c = 2.5
    elif g == 4:
        a = 3.25
        b = 8.5
        c = 1
    elif g == 5:
        a = 0.25
        b = 0.5
        c = 1e-120
    elif g == 6:
        a = 23.75
        b = 1.25
        c = 1e120
    elif g == 7:
        a = 2
        b = 2
        c = 0.5
    var d = LawInputs(m, g, n, a, b, c)
    for i in range(n):
        var u = Float64(1 + (139 * i + 17 * g + 97) % 1027) / 1028
        var p = Float64(1 + (223 * i + 23 * g + 53) % 1027) / 1028
        var v = 0.125 + u * 2.5
        var x = a * v
        if m == 1:
            x = (u - 0.5) * 12
        if m == 2:
            x = v
        if m == 3:
            x = c * v
        if g >= 4 and g <= 6:
            p = ldexp(p, -Int32(i * 37 % 1000))
            x = ldexp(u, Int32(i * 419 % 1969 - 983))
            if m == 1 and i % 2:
                x = -x
            if i == 0:
                x = 1
                p = 0.5
        d.x[i + 1] = x
        d.p[i + 1] = p
    return d^
