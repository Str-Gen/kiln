from std.math import inf, nan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    FixedVectorView,
    VectorRead,
    CrossProductPolicy,
    CheckedFloat64Cross,
    cross_product,
)

comptime Wide = SIMD[DType.int128, 1]


@fieldwise_init
struct UserVector(VectorRead):
    comptime Element = Int32
    comptime dimension = 3

    var x: Int32
    var y: Int32
    var z: Int32

    def read(self, i: Int) raises -> Int32:
        if i == 0:
            return self.x
        if i == 1:
            return self.y
        if i == 2:
            return self.z
        raise Error("invalid coordinate")


struct UserArithmetic(CrossProductPolicy):
    comptime Input = Int32
    comptime Output = Int64

    @staticmethod
    def difference_of_products(
        a: Int32, b: Int32, c: Int32, d: Int32
    ) raises -> Int64:
        return Int64(a) * Int64(b) - Int64(c) * Int64(d)


def test_integer_model() raises:
    for first in range(27):
        var a = Array[Int64, 3](fill=0)
        var code = first
        for i in range(3):
            a[i] = Int64(code % 3 - 1)
            code //= 3
        for second in range(27):
            var b = Array[Int64, 3](fill=0)
            code = second
            for i in range(3):
                b[i] = Int64(code % 3 - 1)
                code //= 3
            var av = FixedVectorView(a)
            var bv = FixedVectorView(b)
            var result = cross_product(av, bv)
            var reversed = cross_product(bv, av)
            var expected = Array[Wide, 3](fill=0)
            for i in range(3):
                for j in range(3):
                    for k in range(3):
                        if i != j and j != k and i != k:
                            var sign = 1 if (j - i + 3) % 3 == 1 else -1
                            expected[i] += Wide(sign) * Wide(a[j]) * Wide(b[k])
            var dot_a = Wide(0)
            var dot_b = Wide(0)
            for i in range(3):
                assert_equal(result[i], expected[i])
                assert_equal(result[i], -reversed[i])
                dot_a += result[i] * Wide(a[i])
                dot_b += result[i] * Wide(b[i])
            assert_equal(dot_a, Wide(0))
            assert_equal(dot_b, Wide(0))


def test_extremes_and_custom() raises:
    var a: Array[Int64, 3] = [Int64.min, Int64.min, Int64.max]
    var b: Array[Int64, 3] = [Int64.max, Int64.min, Int64.min]
    var result = cross_product(FixedVectorView(a), FixedVectorView(b))
    var near_max = Wide.max - (Wide(1) << 63) + 1
    assert_equal(result[0], near_max)
    var custom = cross_product[UserArithmetic](
        UserVector(1, 0, 0), UserVector(0, 1, 0)
    )
    assert_equal(custom[0], Int64(0))
    assert_equal(custom[1], Int64(0))
    assert_equal(custom[2], Int64(1))


def test_checked_float() raises:
    var a: Array[Float64, 3] = [1, 1.0000000000000002, 0]
    var b: Array[Float64, 3] = [1, 1, 0]
    var result = cross_product[CheckedFloat64Cross](
        FixedVectorView(a), FixedVectorView(b)
    )
    assert_equal(result[0], Float64(0))
    assert_equal(result[1], Float64(0))
    assert_equal(result[2], Float64(-2.220446049250313e-16))
    a[0] = 1e-300
    a[1] = 0
    b[0] = 0
    b[1] = 1e-300
    var underflow = cross_product[CheckedFloat64Cross](
        FixedVectorView(a), FixedVectorView(b)
    )
    assert_equal(underflow[2], Float64(0))
    a[0] = inf[.float64]()
    with assert_raises():
        _ = cross_product[CheckedFloat64Cross](
            FixedVectorView(a), FixedVectorView(b)
        )
    a[0] = nan[.float64]()
    with assert_raises():
        _ = cross_product[CheckedFloat64Cross](
            FixedVectorView(a), FixedVectorView(b)
        )
    a[0] = 1e300
    b[1] = 1e300
    with assert_raises():
        _ = cross_product[CheckedFloat64Cross](
            FixedVectorView(a), FixedVectorView(b)
        )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
