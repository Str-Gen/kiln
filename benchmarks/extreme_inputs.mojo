"""Location, scale and exponent grids for radial and maximum laws."""
from std.math import ldexp
from law_inputs import LawInputs


def extreme_inputs(m: Int, g: Int, n: Int) -> LawInputs:
    var scales: List[Float64] = [1.25, 3, 0.25, 0.625, 0.5, 1e-105, 1e105, 2]
    var locations: List[Float64] = [0.125, -2, 0.5, 2, -0.5, 1e-105, -1e105, 1]
    var shapes: List[Float64] = [0.25, -0.375, 0, 1e-10, -2, 0.75, -1, 1.5]
    var powers: List[Float64] = [2.5, 0.75, 1, 3.125, 0.03125, 0.25, 2.25, 40]
    var s = scales[g]
    var mu = locations[g]
    var a = s if m < 2 else mu
    var b = powers[g] if m < 2 else s
    var c = shapes[g]
    var d = LawInputs(m, g, n, a, b, c)
    for i in range(n):
        var u = Float64(1 + (139 * i + 17 * g + 97) % 1027) / 1028
        var p = Float64(1 + (223 * i + 23 * g + 53) % 1027) / 1028
        var z = 10 * u - 3
        if g >= 4 and g < 7:
            p = ldexp(p, -Int32(i * 37 % 1000))
            z = 780 * u - 15
            if m == 3 and c < 0:
                z = 2.0 - 38 * u
        var x = s * (1 + 5 * u)
        if m == 0 and g >= 4 and g < 7:
            x = ldexp(s, Int32(i * 37 % 610))
        elif m == 1:
            x = s * (5 * u)
            if g >= 4 and g < 7:
                x = s * (40 * u)
                if i % 2:
                    x = ldexp(s, Int32(-1 - i * 37 % 526))
        elif m >= 2:
            x = mu + s * z
        d.x[i + 1] = x
        d.p[i + 1] = p
    return d^
