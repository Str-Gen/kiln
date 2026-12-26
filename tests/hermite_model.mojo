"""Direct sums of powers for independent Hermite polynomial checks."""
from std.testing import assert_true


def polynomial(degree: Int, d: Int, x: Float64) -> Float64:
    var total = Float64(0)
    for i in range(d, degree + 1):
        var term = Float64((i % 3) + 1) * Float64(1 if i % 2 == 0 else -1)
        for k in range(d):
            term *= Float64(i - k)
        for _ in range(i - d):
            term *= x
        total += term
    return total


def samples(xs: List[Float64], degree: Int, d: Int) -> List[Float64]:
    var out = List[Float64]()
    for x in xs:
        out.append(polynomial(degree, d, x))
    return out^


def check_polynomial(x: Float64, got: Float64, degree: Int, d: Int) raises:
    var want = polynomial(degree, d, x)
    assert_true(abs(got - want) <= 8e-10 + 2e-10 * abs(want))
