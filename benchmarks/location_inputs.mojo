"""Location, scale, shape and tail fixtures for full real supports."""
from std.math import ldexp
from law_inputs import LawInputs


def location_inputs(m: Int, g: Int, n: Int) -> LawInputs:
    var a = Float64(0.5)
    var b = Float64(1.5)
    var c = Float64(2)
    if g == 1:
        a = -1.25
        b = 0.75
        c = -0.375
    elif g == 2:
        a = 0
        b = 1
        c = 1
    elif g == 3:
        a = 0
        b = 1
        c = 8
    elif g == 4:
        a = 0
        b = 1
        c = -1.5
    elif g == 5:
        a = 0
        b = 1e120
        c = 0.0625
    elif g == 6:
        a = 0
        b = 1e-120
        c = 64
    elif g == 7:
        a = -2
        b = 3.5
        c = 0
    var d = LawInputs(m, g, n, a, b, c)
    for i in range(n):
        var u = Float64(1 + (139 * i + 17 * g + 97) % 1027) / 1028
        var p = Float64(1 + (223 * i + 23 * g + 53) % 1027) / 1028
        var z = (u - 0.5) * 12
        if g == 4 or g == 5 or g == 6:
            p = ldexp(p, Int32(-(i * 37 % (1000 if g == 4 else 550))))
            z = (u - 0.5) * 1510
            if m == 2:
                z = ldexp(
                    2 * u - 1, Int32((i * 59) % (1010 if g == 4 else 600))
                )
            if m == 3:
                z = (u - 0.5) * (Float64(78) if g != 6 else Float64(0.36))
            if i == 0:
                z = 0
                p = 0.5
        d.x[i + 1] = a + b * z
        d.p[i + 1] = p
    return d^
