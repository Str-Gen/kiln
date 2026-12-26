"""Intervals, endpoint modes, narrow tails and beta shapes."""
from std.math import ldexp
from law_inputs import LawInputs


def bounded_inputs(m: Int, g: Int, n: Int) -> LawInputs:
    var a = Float64(0)
    var b = Float64(1)
    var c = Float64(0.375)
    if m == 3:
        a = 2.5
        b = 4.5
        if g == 1:
            a = 0.5
            b = 0.5
        elif g == 2:
            a = 1
            b = 1
        elif g == 3:
            a = 1.75
            b = 0.375
        elif g == 4:
            a = 0.25
            b = 1
        elif g == 5:
            a = 3.125
            b = 0.125
        elif g == 6:
            a = 0.125
            b = 3.125
        elif g == 7:
            a = 1024
            b = 2048
    elif g == 1:
        a = -1
        b = 3
        c = 0.25
    elif g == 2:
        b = 2
        c = 0
    elif g == 3:
        b = 2
        c = 2
    elif g == 4:
        c = 1e-10
    elif g == 5:
        b = 1e120
        c = 1e-80
    elif g == 6:
        a = -1e-120
        b = 0
        c = -1e-220
    elif g == 7:
        a = -10
        b = 2
        c = -8
    var d = LawInputs(m, g, n, a, b, c)
    for i in range(n):
        var u = Float64(1 + (139 * i + 17 * g + 97) % 1027) / 1028
        var p = Float64(1 + (223 * i + 23 * g + 53) % 1027) / 1028
        if g == 4:
            p = ldexp(p, Int32(-(i * 37 % 1000)))
            u = ldexp(u, Int32(-(i * 79 % 1000)))
            if i < 2:
                p = Float64(i)
                u = Float64(i)
        elif g == 5 or g == 6:
            p = ldexp(p, Int32(-(i * 29 % 700)))
            u = ldexp(u, Int32(-(i * 73 % 600)))
        var x = u
        if m != 3:
            x = b - u * (b - a) if g == 6 else a + u * (b - a)
        elif g == 7:
            x = (1 + (u - 0.5) * 0.4) / 3
        d.x[i + 1] = x
        d.p[i + 1] = p
    return d^
