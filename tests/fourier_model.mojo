"""Small direct transforms using the pinned standard complex arithmetic."""

from std.complex import ComplexFloat64 as C
from std.collections import ImmSpan
from std.math import abs, cos, sin, pi
from std.testing import assert_true


def samples(n: Int, seed: Int = 0) -> List[C]:
    var x = List[C](capacity=n)
    for j in range(n):
        var a = Float64((j * 37 + seed) % 29 - 14) / 8
        var b = Float64((j * j + 11 * j + 2 * seed) % 31 - 15) / 16
        x.append(C(a, b))
    return x^


def direct[inverse: Bool = False](v: ImmSpan[C, _]) -> List[C]:
    var n = len(v)
    var y = List[C](capacity=n)
    for k in range(n):
        var x = C(0)
        for j in range(n):
            var angle = (2 * Float64(pi)) * Float64((j * k) % n) / Float64(n)
            var root = C(cos(angle), sin(angle))
            x = x + v[j] * (root if inverse else root.conj())
        y.append(x * (1 / Float64(n)) if inverse else x)
    return y^


def close(got: C, want: C, scale: Float64 = 1) raises:
    var tol = scale * 2e-12
    assert_true(
        abs(got.re - want.re) <= tol and abs(got.im - want.im) <= tol,
        String("got ", got, ", expected ", want, ", tolerance ", tol),
    )
