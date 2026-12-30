"""Compare vector masks and binary search to a linear independent model."""
from std.collections import ImmSpan
from std.math import inf
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal
from datastructures import SampleSplitters, bucket_counts_simd


def _check[d: DType, desc: Bool]() raises:
    comptime T = Scalar[d]
    var values = List[T]()
    for i in range(133):
        values.append(T((i * 37 + 7) % 31))
    for k in [0, 1, 2, 7, 16, 17, 31]:
        var cuts = List[T]()
        for i in range(k):
            cuts.append(T(20 - i // 2 if desc else 3 + i // 2))
        var plan = SampleSplitters[T, descending=desc](cuts=cuts)
        for start in range(4):
            for n in [
                0,
                1,
                2,
                3,
                7,
                8,
                9,
                15,
                16,
                17,
                31,
                32,
                33,
                63,
                64,
                65,
                129,
            ]:
                var data = ImmSpan(values)[start : start + n]
                var want = List[Int](length=k + 1, fill=0)
                for x in data:
                    var index = 0
                    for y in cuts:
                        if y > x if desc else y < x:
                            index += 1
                    assert_equal(plan.bucket(x), index)
                    want[index] += 1
                assert_equal(plan.counts(data), want)
                comptime for width in [1, 2, 4, 8, 16, simd_width_of[d]()]:
                    assert_equal(bucket_counts_simd[width](plan, data), want)


def test_lanes() raises:
    comptime for d in [DType.uint8, DType.int32, DType.uint64, DType.float64]:
        _check[d, False]()
        _check[d, True]()


def test_limits() raises:
    var keys: List[Float32] = [
        -inf[.float32](),
        -0.0,
        0.0,
        inf[.float32](),
        1.0,
        9.0,
        -2.5,
        -inf[.float32](),
        inf[.float32](),
    ]
    var cuts: List[Float32] = [-inf[.float32](), 0.0, inf[.float32]()]
    var plan = SampleSplitters[Float32](cuts=cuts)
    assert_equal(bucket_counts_simd[4](plan, keys), [2, 3, 4, 0])
    var bytes = List[UInt8](length=129, fill=255)
    bytes[0] = 0
    var limits: List[UInt8] = [0, 254, 255]
    var extremes = SampleSplitters[UInt8](cuts=limits)
    assert_equal(bucket_counts_simd[32](extremes, bytes), [1, 0, 128, 0])
    assert_equal(bucket_counts_simd[64](extremes, bytes), [1, 0, 128, 0])


def test_non_numeric() raises:
    var cuts: List[String] = ["abc", "abc", "z"]
    var plan = SampleSplitters[String](cuts=cuts)
    var words: List[String] = ["abc", "a", "def", "z", "zzz"]
    assert_equal(plan.counts(words), [2, 0, 2, 1])
    assert_equal(plan.counts(List[String]()), [0, 0, 0, 0])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
