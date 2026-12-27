from std.testing import TestSuite, assert_equal, assert_raises
from std.math import inf
from datastructures import TriangularMatrix, MatrixError


def _check[u: Bool, d: Bool]() raises:
    for n in range(19):
        var a = TriangularMatrix[u, d](n)
        var k = 0
        for i in range(n):
            for j in range(n):
                if (i < j if u else i > j) or (i == j and not d):
                    a.set(i, j, Float64(1 + 19 * i + j))
                    k += 1
                else:
                    with assert_raises(error=MatrixError.storage_bounds()):
                        a.set(i, j, 0)
        assert_equal(k, a.stored_count())
        var b = a.copy()
        for i in range(n):
            for j in range(n):
                if (i < j if u else i > j) or (i == j and not d):
                    b.set(i, j, 0)
                    assert_equal(a[i, j], Float64(1 + 19 * i + j))
                else:
                    assert_equal(a[i, j], Float64(Int(i == j)))
        with assert_raises(error=MatrixError.index_out_of_bounds()):
            _ = a[n, 0]


def test_layout() raises:
    comptime for u in [False, True]:
        comptime for d in [False, True]:
            _check[u, d]()
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = TriangularMatrix[True, True](Int.max)
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = TriangularMatrix[False, False](-1)
    var a = TriangularMatrix[False, False](1)
    with assert_raises(error=MatrixError.nonfinite_input()):
        a.set(0, 0, inf[.float64]())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
