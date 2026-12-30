from std.collections import Array, MutSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    ArrayMatrixView,
    BigInt,
    MatrixRead,
    MatrixView,
    MinorMatrixView,
    exact_determinant,
    exact_minor,
    small_determinant,
)


def test_minor_entries_and_small_determinant() raises:
    comptime for n in [2, 3, 4]:
        var a = Array[Array[Int64, n], n](fill=Array[Int64, n](fill=0))
        var b = Array[Array[Int64, n - 1], n - 1](
            fill=Array[Int64, n - 1](fill=0)
        )
        for seed in range(40):
            for i in range(n):
                for j in range(n):
                    a[i][j] = Int64(
                        (seed * 19 + 11 * i - 5 * j + seed * (i + 3) * (j + 5))
                        % 17
                        - 8
                    )
            var v = ArrayMatrixView(a)
            assert_equal(
                exact_determinant(v).to_int(), Int(small_determinant(v))
            )
            for r in range(n):
                for c in range(n):
                    for i in range(n - 1):
                        for j in range(n - 1):
                            b[i][j] = a[i + Int(i >= r)][j + Int(j >= c)]
                    assert_equal(
                        exact_minor(v, r, c).to_int(),
                        Int(small_determinant(ArrayMatrixView(b))),
                    )


def test_singleton_empty_minor_indices() raises:
    var data: Array[Array[Int, 1], 1] = [[Int.min]]
    var v = ArrayMatrixView(data)
    assert_equal(exact_determinant(v), BigInt(Int.min))
    assert_equal(exact_minor(v, 0, 0), BigInt(1))
    for k in [-1, 1, Int.min, Int.max]:
        with assert_raises():
            _ = exact_minor(v, k, 0)
        with assert_raises():
            _ = exact_minor(v, 0, k)


def test_full_range_triangles_and_permutation() raises:
    comptime for n in [5, 6, 7, 8]:
        var data = Array[Array[UInt64, n], n](fill=Array[UInt64, n](fill=0))
        var d = BigInt(1)
        var m = BigInt(1)
        for i in range(n):
            var x = UInt64.max - UInt64(i)
            for j in range(i, n):
                data[i][j] = x - UInt64(j - i)
            d = d * BigInt.from_unsigned(x)
            if i != 2:
                m = m * BigInt.from_unsigned(x)
        var v = ArrayMatrixView(data)
        assert_equal(exact_determinant(v), d)
        assert_equal(exact_minor(v, 2, 2), m)
        var first = data[0].copy()
        data[0] = data[n - 1].copy()
        data[n - 1] = first^
        assert_equal(exact_determinant(v), -d)
        data[1] = data[0].copy()
        assert_equal(exact_determinant(v), BigInt())


def test_large_cancellation_and_strided_source() raises:
    var x = BigInt(1)
    for _ in range(15):
        x = x * BigInt(Int.max)
    var a: Array[Array[BigInt, 2], 2] = [
        [x + BigInt(1), x.copy()],
        [x.copy(), x - BigInt(1)],
    ]
    assert_equal(exact_determinant(ArrayMatrixView(a)), BigInt(-1))
    var cells = List[Int64]()
    for i in range(24):
        cells.append(Int64((23 * i * i + 7 * i) % 37))
    var raw = MatrixView(
        MutSpan(cells), 4, 4, offset=21, row_stride=-6, col_stride=-1
    )
    var sub = MinorMatrixView[4, 4, 1, 2](raw)
    var d = exact_determinant(sub)
    assert_equal(d.to_int(), Int(small_determinant(sub)))
    assert_equal(
        exact_minor(sub, 1, 1),
        BigInt(Int(cells[21] * cells[0] - cells[18] * cells[3])),
    )


@fieldwise_init
struct _Probe[o: MutOrigin](MatrixRead):
    comptime Element = Int
    comptime rows = 3
    comptime cols = 3
    var log: MutSpan[Int, Self.o]

    def read(self, row: Int, col: Int) raises -> Int:
        if row == 1 or col == 2:
            raise Error("excluded")
        var k = self.log[0] + 1
        self.log[0] = k
        self.log[k] = 3 * row + col
        return 3 * row + col


def test_read_only_selected_cells_in_order() raises:
    var trace = List[Int](length=10, fill=-1)
    trace[0] = 0
    var v = _Probe(MutSpan(trace))
    with assert_raises():
        _ = exact_minor(v, -1, 0)
    assert_equal(trace[0], 0)
    assert_equal(exact_minor(v, 1, 2), BigInt(-6))
    assert_equal(trace[0], 4)
    for i in range(4):
        assert_equal(trace[i + 1], 6 * (i // 2) + i % 2)
    with assert_raises():
        _ = exact_determinant(v)
    assert_equal(trace[0], 6)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
