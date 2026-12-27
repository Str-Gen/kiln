from std.complex import ComplexFloat64 as C
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    ComplexSparseEntry as E,
    ComplexCSRMatrix as A,
    MatrixError,
)


def test_sparse_product() raises:
    for n in range(16):
        var a = List[E]()
        var b = List[E]()
        for j in range(n):
            for i in range(5):
                if (i + j) % 2:
                    a.append(E(i, j, C(Float64(i), Float64(j))))
            for k in range(8):
                if (k + j) % 3:
                    b.append(E(j, k, C(Float64(k), -1)))
        var x = A(5, n, a)
        var y = A(n, 8, b)
        var z = x.matmul(y)
        assert_equal(z.rows(), 5)
        assert_equal(z.cols(), 8)
        var count = 0
        for i in range(5):
            for k in range(8):
                var v = C(0)
                for j in range(n):
                    v = v + x[i, j] * y[j, k]
                assert_equal(v, z[i, k])
                if v != C(0):
                    count += 1
        assert_equal(z.nnz(), count)


def test_cancellation_and_shapes() raises:
    var a: List[E] = [E(0, 0, C(1, 1)), E(0, 1, C(1, 1))]
    var b: List[E] = [E(0, 0, C(0, 1)), E(1, 0, C(0, -1))]
    var x = A(1, 2, a)
    var y = A(2, 1, b)
    assert_equal(x.matmul(y).nnz(), 0)
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = x.matmul(x)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
