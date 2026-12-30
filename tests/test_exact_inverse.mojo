from std.collections import Array, MutSpan
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    ArrayMatrixView,
    BigInt,
    BigRational,
    MatrixRead,
    exact_inverse,
    small_inverse,
)


def test_two_sided_rational_residual_and_stable_floats() raises:
    comptime for n in range(1, 9):
        var a = Array[Array[Int, n], n](fill=Array[Int, n](fill=0))
        var word = UInt64(20261230)
        for _ in range(3):
            for i in range(n):
                for j in range(n):
                    word = word * 6364136223846793005 + 1442695040888963407
                    a[i][j] = Int((word >> 32) % 11) - 5 + Int(i == j) * 64
            var inv = exact_inverse(ArrayMatrixView(a))
            for i in range(n):
                for j in range(n):
                    var left = BigRational()
                    var right = BigRational()
                    for k in range(n):
                        left = left + BigRational(a[i][k]) * inv[k][j]
                        right = right + inv[i][k] * BigRational(a[k][j])
                    assert_equal(left, BigRational(Int(i == j)))
                    assert_equal(right, left)
                    assert_true(inv[i][j].denominator().sign() > 0)
            comptime if n <= 4:
                var b = Array[Array[Float64, n], n](
                    fill=Array[Float64, n](fill=0)
                )
                for i in range(n):
                    for j in range(n):
                        b[i][j] = Float64(a[i][j])
                var approx = small_inverse(ArrayMatrixView(b))
                for i in range(n):
                    for j in range(n):
                        assert_true(
                            abs(approx[i][j] - inv[i][j].to_float64()) < 1e-14
                        )


def test_full_range_and_nearly_dependent_rows() raises:
    var a: Array[Array[Int64, 2], 2] = [
        [Int64.max, Int64.max - 1],
        [Int64.max - 1, Int64.max - 2],
    ]
    var x = exact_inverse(ArrayMatrixView(a))
    assert_equal(x[0][0], BigRational(2 - Int.max))
    assert_equal(x[0][1], BigRational(Int.max - 1))
    assert_equal(x[1][1], BigRational(-Int.max))
    a[1][1] = 0
    assert_equal(x[1][0], BigRational(Int.max - 1))
    var u: Array[Array[UInt64, 1], 1] = [[UInt64.max]]
    var single = exact_inverse(ArrayMatrixView(u))
    assert_equal(
        single[0][0], BigRational(BigInt(1), BigInt.from_unsigned(UInt64.max))
    )


def test_negative_determinant_and_reduced_components() raises:
    var x = BigInt(1)
    for _ in range(17):
        x = x * BigInt(Int.max)
    var a: Array[Array[BigInt, 2], 2] = [
        [BigInt(), BigInt(3) * x],
        [BigInt(2) * x, BigInt(5) * x],
    ]
    var inv = exact_inverse(ArrayMatrixView(a))
    assert_equal(inv[0][0], BigRational(BigInt(-5), BigInt(6) * x))
    assert_equal(inv[0][1], BigRational(BigInt(1), BigInt(2) * x))
    assert_equal(inv[1][0], BigRational(BigInt(1), BigInt(3) * x))
    assert_equal(inv[1][1], BigRational())


def test_exact_singularity_rejected() raises:
    comptime for n in [1, 2, 4, 8]:
        var a = Array[Array[Int, n], n](fill=Array[Int, n](fill=0))
        with assert_raises():
            _ = exact_inverse(ArrayMatrixView(a))
        comptime if n > 1:
            for i in range(n - 1):
                a[i][i] = Int.max
            for j in range(n):
                a[n - 1][j] = a[0][j]
            with assert_raises():
                _ = exact_inverse(ArrayMatrixView(a))


@fieldwise_init
struct _Reads[o: MutOrigin](MatrixRead):
    comptime Element = Int
    comptime rows = 2
    comptime cols = 2
    var pos: MutSpan[Int, Self.o]

    def read(self, i: Int, j: Int) raises -> Int:
        if self.pos[0] != i * 2 + j:
            raise Error("out of order or repeat")
        self.pos[0] += 1
        return 2 * Int(i == j)


def test_inverse_source_order_and_error() raises:
    var pos = List[Int](length=1, fill=0)
    var x = _Reads(MutSpan(pos))
    var a = exact_inverse(x)
    assert_equal(pos[0], 4)
    assert_equal(a[1][1], BigRational(1, 2))
    with assert_raises():
        _ = exact_inverse(x)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
