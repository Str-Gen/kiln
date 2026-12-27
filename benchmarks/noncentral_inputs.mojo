"""Noncentral laws at central, moderate, concentrated and tail cases."""
from std.math import ldexp
from law_inputs import LawInputs


def noncentral_inputs(m: Int, g: Int, n: Int) -> LawInputs:
    var first: List[Float64] = [3, 0.5, 2, 12, 1, 7.5, 30, 4]
    var second: List[Float64] = [5, 1.25, 2, 18, 3, 2.25, 40, 9]
    var power: List[Float64] = [2.5, 0.125, 0, 23, 1, 6.25, 96, 12]
    var shift: List[Float64] = [1, -0.5, 0, 2.25, -2, 0.75, 6, -3.5]
    var a = first[g]
    var b = second[g]
    var c = shift[g] if m == 3 else power[g]
    var d = LawInputs(m, g, n, a, b, c)
    for i in range(n):
        var u = Float64(1 + (139 * i + 17 * g + 97) % 1027) / 1028
        var p = Float64(1 + (223 * i + 23 * g + 53) % 1027) / 1028
        var x = u
        if m == 1:
            x = (a + c) * u * 2.5
        elif m == 2:
            x = (1 + c / a) * u / (1 - u)
        elif m == 3:
            x = c + 14 * u - 7
        if g in (4, 5):
            p = ldexp(p, -Int32((i * 37) % 360))
            var v = i * 17 % 190
            if m == 0:
                x = ldexp(u, -Int32(v)) if i % 2 else 1 - ldexp(
                    u, -Int32(v % 36)
                )
            elif m < 3:
                x = ldexp(u, -Int32(v)) if i % 2 else 700 * u
            else:
                x = ldexp(2 * u - 1, Int32(v % 52))
        d.x[i + 1] = x
        d.p[i + 1] = p
    return d^
