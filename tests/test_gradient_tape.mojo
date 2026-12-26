from std.math import exp, sin, cos, inf, nan
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import GradientTape, UnaryDerivative, DifferentiationError


struct _Cube(UnaryDerivative):
    @staticmethod
    def evaluate[
        width: Int
    ](x: SIMD[.float64, width]) raises DifferentiationError -> Tuple[
        SIMD[.float64, width], SIMD[.float64, width]
    ]:
        return x * x * x, 3 * x * x


struct _BadSlope(UnaryDerivative):
    @staticmethod
    def evaluate[
        width: Int
    ](x: SIMD[.float64, width]) raises DifferentiationError -> Tuple[
        SIMD[.float64, width], SIMD[.float64, width]
    ]:
        return x, SIMD[.float64, width](inf[DType.float64]())


def _close(x: Float64, y: Float64) raises:
    assert_true(abs(x - y) <= 2e-11 * (1 + abs(y)))


def test_shared_and_repeated_roots() raises:
    var t = GradientTape[1]()
    var x = t.variable(3.0)
    var y = t.variable(2.0)
    var xy = t.mul(x, y)
    var square = t.mul(xy, xy)
    var z = t.add(square, xy)
    var dead = t.exp(y)
    var g = t.gradient(z)
    assert_equal(t.value(z), 42.0)
    assert_equal(g[x], 26.0)
    assert_equal(g[y], 39.0)
    assert_equal(g[dead], 0.0)
    var target: List[Int] = [xy, square, xy]
    var weight: List[Float64] = [1, 0.5, -2]
    var v = t.vjp(target, weight)
    assert_equal(v[x], 10.0)
    assert_equal(v[y], 15.0)
    assert_equal(v[square], 0.5)
    assert_equal(v[xy], 5.0)
    assert_equal(t.gradient(z), g)
    assert_equal(t.gradient(x)[y], 0.0)
    assert_equal(t.gradient(x)[x], 1.0)
    target.clear()
    weight.clear()
    assert_equal(t.vjp(target, weight), List[Float64](length=len(t), fill=0))


def test_checkpoints_and_failures_leave_nodes_intact() raises:
    comptime E = DifferentiationError
    var t = GradientTape[1]()
    with assert_raises(error=E.invalid_node(0)):
        _ = t.gradient(0)
    with assert_raises(error=E.nonfinite_input()):
        _ = t.variable(nan[DType.float64]())
    var i = t.variable(1)
    var j = t.variable(0)
    var root = t.mul(i, j)
    var n = len(t)
    var g = t.gradient(root)
    with assert_raises(error=E.invalid_node(-1)):
        _ = t.add(i, -1)
    with assert_raises(error=E.invalid_node(3)):
        _ = t.value(3)
    with assert_raises(error=E.domain_error()):
        _ = t.div(i, j)
    with assert_raises(error=E.domain_error()):
        _ = t.sqrt(j)
    with assert_raises(error=E.domain_error()):
        _ = t.log(j)
    with assert_raises(error=E.nonfinite_result()):
        _ = t.unary[_BadSlope](i)
    var targets: List[Int] = [i, j]
    var weights: List[Float64] = [1]
    with assert_raises(error=E.invalid_shape()):
        _ = t.vjp(targets, weights)
    weights.append(inf[DType.float64]())
    with assert_raises(error=E.nonfinite_input()):
        _ = t.vjp(targets, weights)
    with assert_raises(error=E.invalid_node(4)):
        t.rewind(4)
    assert_equal(len(t), n)
    for _ in range(1024):
        _ = t.add(i, j)
    assert_equal(t.gradient(root)[i], g[i])
    t.rewind(n)
    assert_equal(t.gradient(root), g)
    t.rewind(2)
    with assert_raises(error=E.invalid_node(root)):
        _ = t.gradient(root)
    assert_equal(t.sub(i, j), root)
    t.rewind(0)
    assert_equal(len(t), 0)
    assert_equal(g[j], 1.0)


def test_reverse_accumulation_range() raises:
    comptime E = DifferentiationError
    var t = GradientTape[1]()
    var x = t.variable(0)
    var scale = t.variable(1e300)
    var y = t.mul(x, scale)
    var z = t.mul(y, scale)
    with assert_raises(error=E.nonfinite_result()):
        _ = t.gradient(z)
    # A failed sweep stores no adjoints in the tape.
    assert_equal(t.gradient(y)[x], 1e300)
    assert_equal(t.gradient(x)[x], 1.0)
    var n = len(t)
    with assert_raises(error=E.nonfinite_result()):
        _ = t.mul(scale, scale)
    assert_equal(len(t), n)
    var divided = t.div(scale, scale)
    assert_equal(t.value(divided), 1.0)
    assert_equal(t.gradient(divided)[scale], 0.0)


def test_elementary_and_custom_operations() raises:
    for i in range(1, 65):
        var a = Float64(i) / 32
        var t = GradientTape[1]()
        var x = t.variable(a)
        var s = t.sin(x)
        var c = t.cos(x)
        var e = t.exp(x)
        var l = t.log(x)
        var root = t.sqrt(x)
        var p = t.unary[_Cube](x)
        var z = t.mul(s, e)
        var minus = t.neg(c)
        var identity = t.mul(root, root)
        var ratio = t.div(p, x)
        _close(t.gradient(z)[x], exp(a) * (sin(a) + cos(a)))
        _close(t.gradient(minus)[x], sin(a))
        _close(t.gradient(l)[x], 1 / a)
        _close(t.gradient(p)[x], 3 * a * a)
        _close(t.gradient(identity)[x], 1)
        _close(t.gradient(ratio)[x], 2 * a)
        _close(t.value(ratio), a * a)


def test_independent_lanes() raises:
    comptime for w in [1, 2, 4, 8]:
        comptime V = SIMD[.float64, w]
        var tape = GradientTape[w]()
        var a = V(0)
        var b = V(0)
        for k in range(w):
            a[k] = Float64(k + 1) / 8
            b[k] = 2 - a[k]
        var x = tape.variable(a)
        var y = tape.variable(b)
        var z = tape.mul(x, y)
        var square = tape.mul(z, z)
        var cube = tape.unary[_Cube](x)
        var product = tape.add(square, cube)
        var g = tape.gradient(product)
        var roots: List[Int] = [product, z]
        var weights: List[V] = [a, b]
        var v = tape.vjp(roots, weights)
        for k in range(w):
            var dx = 2 * a[k] * b[k] * b[k] + 3 * a[k] * a[k]
            _close(g[x][k], dx)
            _close(g[y][k], 2 * a[k] * a[k] * b[k])
            _close(v[x][k], dx * a[k] + b[k] * b[k])
        a[w - 1] = 0
        var invalid = tape.variable(a)
        var n = len(tape)
        with assert_raises(error=DifferentiationError.domain_error()):
            _ = tape.div(y, invalid)
        assert_equal(len(tape), n)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
