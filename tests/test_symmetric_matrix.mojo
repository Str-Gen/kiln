from std.collections import Span
from std.math import nan, inf
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import MatrixError, MatrixView, SymmetricMatrix


def _check[upper: Bool]() raises:
    for n in [0, 1, 2, 3, 7, 8, 17, 32, 63]:
        var a = SymmetricMatrix[upper](n)
        assert_equal(a.rows(), n)
        assert_equal(a.cols(), n)
        assert_equal(a.stored_count(), n * (n + 1) // 2)
        var model = List[Float64](length=n * n, fill=0)
        var s = UInt64(20261227)
        for k in range(n * n * 4):
            s = s * 6364136223846793005 + 1442695040888963407
            var i = Int(s % UInt64(n))
            var j = Int((s >> 17) % UInt64(n))
            var v = Float64(k - 139) / 8
            a.set(i, j, v)
            model[i * n + j] = v
            model[j * n + i] = v
            assert_equal(a[j, i], v)
        assert_equal(a.to_dense(), model)
        var packed = List[Float64]()
        for i in range(n):
            for j in range(n):
                assert_equal(a[i, j], model[i * n + j])
                if i == j or ((i < j) == upper):
                    packed.append(model[i * n + j])
        assert_equal(len(packed), len(a.values()))
        for i in range(len(packed)):
            assert_equal(packed[i], a.values()[i])
        var copy = SymmetricMatrix[upper](n, packed)
        var twin = a.copy()
        if n > 0:
            packed[0] = 10001
            a.set(0, 0, 10002)
        assert_equal(copy.to_dense(), model)
        assert_equal(twin.to_dense(), model)


def test_reflection_and_packing() raises:
    _check[False]()
    _check[True]()


def test_strided_dense_import() raises:
    var storage: List[Float64] = [9, 1, 2, 3, 9, 2, 4, 5, 9, 3, 5, 6, 9]
    var view = MatrixView(
        Span(storage), 3, 3, offset=11, row_stride=-4, col_stride=-1
    )
    var a = SymmetricMatrix[True].from_dense(view)
    var b = SymmetricMatrix[False].from_dense(view.transpose())
    assert_equal(a.to_dense(), b.to_dense())
    assert_equal(a[0, 0], 6)
    assert_equal(a[0, 2], 3)
    view[0, 1] = 7
    with assert_raises(error=MatrixError.asymmetric()):
        _ = SymmetricMatrix[False].from_dense(view)
    view[0, 1] = inf[DType.float64]()
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = SymmetricMatrix[True].from_dense(view)
    assert_equal(a[0, 1], 5)
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = SymmetricMatrix[True].from_dense(MatrixView(Span(storage), 2, 3))


def test_size_values_and_bounds() raises:
    for n in [-1, Int.max, 1 << 32]:
        with assert_raises(error=MatrixError.invalid_shape()):
            _ = SymmetricMatrix[False](n)
    var bad: List[Float64] = [1, nan[DType.float64](), 2]
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = SymmetricMatrix[True](2, bad)
    with assert_raises(error=MatrixError.storage_bounds()):
        _ = SymmetricMatrix[True](3, bad)
    var a = SymmetricMatrix[False](2)
    for i in [-1, 2, Int.max]:
        with assert_raises(error=MatrixError.index_out_of_bounds()):
            _ = a[0, i]
        with assert_raises(error=MatrixError.index_out_of_bounds()):
            a.set(i, 0, 1)
    with assert_raises(error=MatrixError.nonfinite_input()):
        a.set(1, 0, inf[DType.float64]())
    assert_equal(a[0, 1], 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
