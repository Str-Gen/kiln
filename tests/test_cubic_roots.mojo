from std.testing import TestSuite, assert_equal, assert_true
from std.math import nextafter, inf, nan, sqrt
from std.memory import bitcast
from datastructures import cubic_roots, PolynomialRootError


def _check(
    a: Float64,
    b: Float64,
    c: Float64,
    d: Float64,
    expected: List[Float64],
) raises:
    comptime for width in [1, 2, 4]:
        var roots = cubic_roots[width](a, b, c, d)
        assert_equal(len(roots), len(expected))
        for i in range(len(roots)):
            assert_equal(
                bitcast[.uint64](roots[i]), bitcast[.uint64](expected[i])
            )


def test_factored_cubics() raises:
    for i in range(-4, 5):
        for j in range(i, 5):
            for k in range(j, 5):
                var x = Float64(i) / 2
                var y = Float64(j) / 2
                var z = Float64(k) / 2
                var s: Float64 = -2 if (i + j + k) % 2 else 4
                _check(
                    s,
                    -s * (x + y + z),
                    s * (x * y + x * z + y * z),
                    -s * x * y * z,
                    [x, y, z],
                )


def test_lower_degrees() raises:
    _check(0, 0, 0, -42, [])
    _check(0, 0, -2, 1, [0.5])
    _check(0, -2, 0, -1, [])
    _check(0, 1, 4, 4, [-2, -2])
    var r = sqrt(Float64(2))
    _check(0, 1, 0, -2, [-r, r])
    _check(1, 0, 1, 0, [0])


def test_nearly_double() raises:
    _check(1, 0, -3, 2, [-2, 1, 1])
    var down = nextafter(Float64(2), Float64(1))
    var up = nextafter(Float64(2), Float64(3))
    var r = cubic_roots(1, 0, -3, down)
    assert_equal(len(r), 3)
    assert_true(r[0] < 0 and 0 < r[1] < 1 and 1 < r[2])
    _check(1, 0, -3, down, r)
    _check(1, 0, -3, up, [-2])


def test_rounding_and_scale() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var largest = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    _check(0, 0, 2, -tiny, [0])
    _check(0, 0, 2, tiny, [0])
    _check(0, 0, 2, -3 * tiny, [2 * tiny])
    _check(0, 0, -2, -3 * tiny, [-2 * tiny])
    _check(0, 0, 1, largest, [-largest])
    _check(0, 0, 1, -largest, [largest])
    _check(1, 0, 0, -tiny, [bitcast[.float64](UInt64(1023 - 358) << 52)])
    _check(largest, 0, -largest, 0, [-1, 0, 1])
    _check(tiny, 0, -tiny, 0, [-1, 0, 1])
    _check(0, 1, -largest, tiny, [0, largest])


def _error(
    a: Float64,
    b: Float64,
    c: Float64,
    d: Float64,
    expected: PolynomialRootError,
) raises:
    try:
        _ = cubic_roots(a, b, c, d)
    except err:
        assert_equal(err, expected)
        return
    assert_true(False)


def test_typed_errors() raises:
    var tiny = bitcast[.float64](UInt64(1))
    _error(0, 0, 0, 0, .zero_polynomial)
    _error(0, nan[.float64](), 1, 1, .nonfinite_coefficient)
    _error(inf[.float64](), 0, 0, 0, .nonfinite_coefficient)
    _error(0, 0, tiny, 1, .out_of_range)
    _error(0, 0, -tiny, 1, .out_of_range)


def test_widely_separated_exponents() raises:
    for exponent in range(-537, 512, 29):
        var x = bitcast[.float64](UInt64(1023 + exponent) << 52)
        # Exact square, including a subnormal at exponent -537.
        _check(1, 0, -x * x, 0, [-x, 0, x])
    var tiny = bitcast[.float64](UInt64(1))
    var largest = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    # One root is strictly above the largest finite value even though
    # rounding to nearest would still produce that value.
    _error(0, 1, -largest, -tiny, .out_of_range)
    _error(0, 1, largest, -tiny, .out_of_range)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
