from std.collections import Array, MutSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    ArrayMatrixView,
    BigInt,
    MatrixRead,
    exact_cofactor,
    exact_cofactors,
    exact_determinant,
    exact_minor,
)


def test_signs_and_row_and_column_expansions() raises:
    comptime for n in range(1, 9):
        var a = Array[Array[Int, n], n](fill=Array[Int, n](fill=0))
        for seed in range(5):
            for i in range(n):
                for j in range(n):
                    a[i][j] = (
                        13 * i * j + seed * (i + 19 * j) + i * i + 7 * j * j
                    ) % 23 - 11
            if seed == 2 and n > 1:
                a[n - 1] = a[0].copy()
            var v = ArrayMatrixView(a)
            var c = exact_cofactors(v)
            var d = exact_determinant(v)
            for i in range(n):
                var row = BigInt()
                var col = BigInt()
                for j in range(n):
                    var minor = exact_minor(v, i, j)
                    if (i + j) & 1:
                        minor = -minor
                    assert_equal(c[i][j], minor)
                    assert_equal(exact_cofactor(v, i, j), minor)
                    row = row + BigInt(a[i][j]) * c[i][j]
                    col = col + BigInt(a[j][i]) * c[j][i]
                assert_equal(row, d)
                assert_equal(col, d)


def test_all_binary_three_by_three_tables() raises:
    var a = Array[Array[Int64, 3], 3](fill=Array[Int64, 3](fill=0))
    for mask in range(512):
        for i in range(9):
            a[i // 3][i % 3] = Int64((mask >> i) & 1)
        var c = exact_cofactors(ArrayMatrixView(a))
        for i in range(3):
            var p = (i + 1) % 3
            var q = (i + 2) % 3
            for j in range(3):
                var s = (j + 1) % 3
                var t = (j + 2) % 3
                var x = a[p][s] * a[q][t] - a[p][t] * a[q][s]
                assert_equal(c[i][j].to_int(), Int(x))


def test_cofactors_at_singular_and_zero_cells() raises:
    var data = Array[Array[BigInt, 4], 4](fill=Array[BigInt, 4](fill=BigInt()))
    var x = BigInt.from_unsigned(UInt64.max)
    for i in range(3):
        data[i][i] = x.copy()
    var c = exact_cofactors(ArrayMatrixView(data))
    var p = x * x * x
    for i in range(4):
        for j in range(4):
            assert_equal(c[i][j], p.copy() if i == 3 and j == 3 else BigInt())
    data[2][2] = BigInt()
    var zero = exact_cofactors(ArrayMatrixView(data))
    for i in range(4):
        for j in range(4):
            assert_equal(zero[i][j], BigInt())
    assert_equal(c[3][3], p)


@fieldwise_init
struct _Trace[o: MutOrigin](MatrixRead):
    comptime Element = UInt64
    comptime rows = 4
    comptime cols = 4
    var next: MutSpan[Int, Self.o]
    var stop: Int

    def read(self, i: Int, j: Int) raises -> UInt64:
        if i * 4 + j != self.next[0] or self.next[0] == self.stop:
            raise Error("read order")
        self.next[0] += 1
        return UInt64.max if i == j else UInt64(0)


def test_one_pass_and_failed_reads() raises:
    var positions = List[Int](length=1, fill=0)
    var a = _Trace(MutSpan(positions), 16)
    var c = exact_cofactors(a)
    assert_equal(positions[0], 16)
    var x = BigInt.from_unsigned(UInt64.max)
    assert_equal(c[0][0], x * x * x)
    for k in range(16):
        positions[0] = 0
        with assert_raises():
            _ = exact_cofactors(_Trace(MutSpan(positions), k))
        assert_equal(positions[0], k)
    positions[0] = 0
    with assert_raises():
        _ = exact_cofactor(a, 0, -1)
    with assert_raises():
        _ = exact_cofactor(a, Int.max, 3)
    assert_equal(positions[0], 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
