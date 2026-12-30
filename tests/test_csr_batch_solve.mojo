from std.testing import TestSuite, assert_equal, assert_raises
from std.memory import bitcast
from std.math import nan
from datastructures import (
    CSRTriangular,
    TriangularMatrix,
    CSRMatrix,
    SparseEntry,
    MatrixError,
    csr_lower,
    csr_upper,
)
from csr_solve_model import system, planted


def check[
    unit: Bool, o: ImmOrigin, upper: Bool, //
](
    view: CSRTriangular[unit, o, upper], packed: TriangularMatrix[upper, unit]
) raises:
    for m in range(18):
        comptime for tr in [False, True]:
            var x, b = planted(packed, m, tr)
            var rhs: List[Float64] = [nan[.float64]()]
            rhs.extend(b.copy())
            rhs.append(nan[.float64]())
            comptime for w in [1, 2, 4, 8]:
                var got = view.solve_many[w, tr](rhs[1 : 1 + len(b)], m)
                assert_equal(got, x)
            if not tr:
                assert_equal(x, packed.solve_many[1](b, m))
            for i in range(len(b)):
                b[i] = Float64((7 * i) % 31 - 14) / 13
            var expected = List[Float64](length=len(b), fill=0)
            for col in range(m):
                var one = List[Float64]()
                for i in range(view.order()):
                    one.append(b[i * m + col])
                var y = view.solve_transpose(one) if tr else view.solve(one)
                for i in range(view.order()):
                    expected[i * m + col] = y[i]
            comptime for w in [1, 2, 4, 8]:
                var got = view.solve_many[w, tr](b, m)
                for i in range(len(b)):
                    assert_equal(
                        bitcast[.uint64](got[i]), bitcast[.uint64](expected[i])
                    )


def test_all_policies_and_tails() raises:
    for n in [0, 1, 7, 18]:
        comptime for unit in [False, True]:
            var lo, p = system[False, unit](n)
            check(csr_lower[unit](lo), p)
            var hi, q = system[True, unit](n)
            check(csr_upper[unit](hi), q)


def test_empty_and_invalid_shapes() raises:
    var a = CSRMatrix(0, 0)
    var v = List[Float64]()
    assert_equal(len(csr_upper(a).solve_many[8](v, Int.max)), 0)
    var b = CSRMatrix(3, 3)
    var view = csr_lower[True](b)
    assert_equal(len(view.solve_many[4, True](v, 0)), 0)
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = view.solve_many(v, -1)
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = view.solve_many(v, Int.max)
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = view.solve_many(v, 1)


def test_atomic_failures() raises:
    var e: List[SparseEntry] = [{0, 1, 2}]
    var a = CSRMatrix(2, 2, e)
    var view = csr_upper[True](a)
    comptime for tr in [False, True]:
        var v = List[Float64](length=34, fill=0)
        var pos = 16 if tr else 33
        v[pos] = Float64.max_finite
        with assert_raises(error=MatrixError.arithmetic_failure()):
            _ = view.solve_many[8, tr](v, 17)
        assert_equal(v[pos], Float64.max_finite)
        v[32] = nan[.float64]()
        with assert_raises(error=MatrixError.nonfinite_input()):
            _ = view.solve_many[8, tr](v, 17)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
