from std.collections import Span
from std.math import nan, inf
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import MatrixError, SymmetricMatrix


def _sequence[upper: Bool, width: Int]() raises:
    for n in [0, 1, 2, 4, 7, 9, 16, 17, 33, 65]:
        var a = SymmetricMatrix[upper](n)
        var dense = List[Float64](length=n * n, fill=0)
        var input = List[Float64](length=n + 2, fill=inf[DType.float64]())
        var x = Span(input)[1 : n + 1]
        for k in range(9):
            var scale = Float64(k - 4) / 13
            for i in range(n):
                x[i] = Float64((k * 89 + i * 3) % 23 - 7) / 37
            a.rank_one_update[width](scale, x)
            for i in range(n):
                for j in range(n):
                    var v = scale * x[min(i, j)]
                    dense[i * n + j] = v.fma(x[max(i, j)], dense[i * n + j])
            assert_equal(a.to_dense(), dense)


def test_rank_one_both_orders_all_widths() raises:
    _sequence[False, 1]()
    _sequence[True, 1]()
    _sequence[False, 2]()
    _sequence[True, 2]()
    _sequence[False, 4]()
    _sequence[True, 4]()
    _sequence[False, 8]()
    _sequence[True, 8]()


def test_independent_outer_product() raises:
    var a = SymmetricMatrix[True](5)
    var x: List[Float64] = [2, -3, 7, 0, 11]
    for i in range(5):
        a.set(i, i, 1)
    a.rank_one_update(-2, x)
    for i in range(5):
        for j in range(5):
            assert_equal(a[i, j], Float64(i == j) - 2 * x[i] * x[j])


def test_atomic_failures() raises:
    var a = SymmetricMatrix[False](19)
    var x = List[Float64](length=19, fill=1)
    a.rank_one_update[4](1, x)
    var before = a.to_dense()
    with assert_raises(error=MatrixError.incompatible_shapes()):
        a.rank_one_update(2, Span(x)[:18])
    with assert_raises(error=MatrixError.nonfinite_input()):
        a.rank_one_update(inf[DType.float64](), x)
    x[18] = nan[DType.float64]()
    with assert_raises(error=MatrixError.nonfinite_input()):
        a.rank_one_update[4](0, x)
    x[18] = 1e200
    with assert_raises(error=MatrixError.arithmetic_failure()):
        a.rank_one_update[8](1, x)
    assert_equal(a.to_dense(), before)
    x[11] = 1e308
    with assert_raises(error=MatrixError.arithmetic_failure()):
        a.rank_one_update[4](4, x)
    assert_equal(a.to_dense(), before)


def test_overflow_inside_a_vector_group() raises:
    var a = SymmetricMatrix[True](16)
    var b = SymmetricMatrix[False](16)
    var x = List[Float64](length=16, fill=1)
    x[7] = 1e200
    with assert_raises(error=MatrixError.arithmetic_failure()):
        a.rank_one_update[8](1, x)
    with assert_raises(error=MatrixError.arithmetic_failure()):
        b.rank_one_update[8](1, x)
    for value in a.values():
        assert_equal(value, 0)
    for value in b.values():
        assert_equal(value, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
