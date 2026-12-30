from std.collections import Array, MutSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    ArrayMatrixView,
    BigInt,
    MatrixRead,
    exact_adjugate,
    exact_adjugate_and_determinant,
    exact_cofactors,
    exact_determinant,
)


def test_two_sided_identity() raises:
    comptime for n in range(1, 9):
        var a = Array[Array[Int64, n], n](fill=Array[Int64, n](fill=0))
        var word = UInt64(20261230)
        for q in range(6):
            for i in range(n):
                for j in range(n):
                    word = word * 6364136223846793005 + 1442695040888963407
                    a[i][j] = Int64(word) if q > 2 else Int64(word % 13) - 6
            if (q == 0 or q == 5) and n > 1:
                a[0] = a[n - 1].copy()
            var v = ArrayMatrixView(a)
            var adj, d = exact_adjugate_and_determinant(v)
            var c = exact_cofactors(v)
            assert_equal(d, exact_determinant(v))
            for i in range(n):
                for j in range(n):
                    assert_equal(adj[i][j], c[j][i])
                    var left = BigInt()
                    var right = BigInt()
                    for k in range(n):
                        left = left + BigInt(Int(a[i][k])) * adj[k][j]
                        right = right + adj[i][k] * BigInt(Int(a[k][j]))
                    var target = d.copy() if i == j else BigInt()
                    assert_equal(left, target)
                    assert_equal(right, target)


def test_singular_nonzero_and_empty_minor() raises:
    var a: Array[Array[Int, 2], 2] = [[3, 6], [1, 2]]
    var c = exact_adjugate(ArrayMatrixView(a))
    a[1][1] = 100
    assert_equal(c[0][0], BigInt(2))
    assert_equal(c[0][1], BigInt(-6))
    assert_equal(c[1][0], BigInt(-1))
    assert_equal(c[1][1], BigInt(3))
    var z: Array[Array[BigInt, 1], 1] = [[BigInt()]]
    var one, d = exact_adjugate_and_determinant(ArrayMatrixView(z))
    assert_equal(d, BigInt())
    assert_equal(one[0][0], BigInt(1))


def test_double_adjugate_three_by_three() raises:
    var a: Array[Array[Int, 3], 3] = [[7, 8, 2], [-1, 0, 9], [3, 4, 5]]
    var x, d = exact_adjugate_and_determinant(ArrayMatrixView(a))
    var y = exact_adjugate(ArrayMatrixView(x))
    for i in range(3):
        for j in range(3):
            assert_equal(y[i][j], d * BigInt(a[i][j]))


@fieldwise_init
struct _Reads[o: MutOrigin](MatrixRead):
    comptime Element = UInt64
    comptime rows = 2
    comptime cols = 2
    var pos: MutSpan[Int, Self.o]

    def read(self, i: Int, j: Int) raises -> UInt64:
        if self.pos[0] != i * 2 + j:
            raise Error("out of order or repeat")
        self.pos[0] += 1
        return UInt64(3 * i + j + 1)


def test_one_snapshot_for_both_results() raises:
    var data = List[Int](length=1, fill=0)
    var a = _Reads(MutSpan(data))
    var adj, d = exact_adjugate_and_determinant(a)
    assert_equal(data[0], 4)
    assert_equal(d, BigInt(-3))
    assert_equal(adj[1][0], BigInt(-4))
    with assert_raises():
        _ = exact_adjugate(a)


def test_fast_path_bounds_against_bigint_inputs() raises:
    var exponents: Array[Int, 8] = [62, 30, 20, 14, 11, 8, 7, 5]
    comptime for n in range(1, 9):
        var limit = 1 << exponents[n - 1]
        var a = Array[Array[Int, n], n](fill=Array[Int, n](fill=0))
        var big = Array[Array[BigInt, n], n](
            fill=Array[BigInt, n](fill=BigInt())
        )
        for v in [
            limit - 1,
            limit,
            limit + 1,
            -limit,
            -limit - 1,
            Int.min,
            Int.max,
        ]:
            for i in range(n):
                for j in range(n):
                    var x = v if i == j else (-2 if i < j else 3)
                    a[i][j] = x
                    big[i][j] = BigInt(x)
            var adj, d = exact_adjugate_and_determinant(ArrayMatrixView(a))
            var ref_adj, ref_d = exact_adjugate_and_determinant(
                ArrayMatrixView(big)
            )
            assert_equal(d, ref_d)
            assert_equal(exact_determinant(ArrayMatrixView(a)), ref_d)
            for i in range(n):
                for j in range(n):
                    assert_equal(adj[i][j], ref_adj[i][j])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
