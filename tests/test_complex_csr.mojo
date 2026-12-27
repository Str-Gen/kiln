from std.complex import ComplexFloat64 as C
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    ComplexSparseEntry as E,
    ComplexCSRMatrix as A,
    MatrixError,
)
from std.math import inf


def test_structure_and_exact_sums() raises:
    var items: List[E] = [
        E(2, 0, C(-1, 4)),
        E(0, 3, C(1e40, 5)),
        E(1, 0, C(4)),
        E(0, 3, C(1, -5)),
        E(0, 1, C(0, 1)),
        E(0, 3, C(-1e40)),
        E(1, 0, C(-4)),
    ]
    var a = A(3, 4, items)
    items.clear()
    assert_equal(a.nnz(), 3)
    assert_equal(a[0, 3], C(1))
    assert_equal(a[0, 1], C(0, 1))
    assert_equal(a[1, 0], C(0))
    assert_equal(a[2, 0], C(-1, 4))
    assert_equal(a.row_offsets()[1], 2)
    assert_equal(a.row_offsets()[2], 2)
    assert_equal(a.column_indices()[0], 1)
    assert_equal(a.values()[1], C(1))
    with assert_raises(error=MatrixError.index_out_of_bounds()):
        _ = a[3, 0]


def test_invalid() raises:
    var items: List[E] = [E(1, 0, C(0, inf[.float64]()))]
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = A(2, 2, items)
    with assert_raises(error=MatrixError.index_out_of_bounds()):
        _ = A(1, 2, items)
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = A(-1, 2)
    with assert_raises(error=MatrixError.storage_bounds()):
        _ = A(Int.max, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
