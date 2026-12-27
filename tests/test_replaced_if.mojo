from std.collections import ImmSpan
from std.iter import IterableOwned, Iterator, StopIteration
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    replaced_if,
    ReplaceIf,
    LanePredicate,
    transform_lanes,
    StridedView,
)


def test_order_and_early_break() raises:
    var trace = List[Int]()

    def odd(x: Int) {mut trace} -> Bool:
        trace.append(x)
        return x % 2 == 1

    var input: List[Int] = [4, 3, 2, 1, 7]
    var got = List[Int]()
    var a = replaced_if(input, odd, -9)
    for x in a^:
        got.append(x)
        if x == 2:
            break
    var ans: List[Int] = [4, -9, 2]
    var calls: List[Int] = [4, 3, 2]
    assert_equal(got, ans)
    assert_equal(trace, calls)
    assert_equal(input[1], 3)


struct _Sporadic(IterableOwned, Iterator, Movable):
    comptime Element = Int
    comptime IteratorOwnedType = Self
    var n: Int

    def __init__(out self):
        self.n = 0

    def __iter__(var self) -> Self:
        return self^

    def __next__(mut self) raises StopIteration -> Int:
        self.n += 1
        if self.n == 2:
            raise StopIteration()
        return self.n


def test_first_exhaustion_sticks() raises:
    var a = replaced_if(_Sporadic(), lambda x: x == 1, 9)
    assert_equal(next(a), 9)
    for _ in range(3):
        with assert_raises():
            _ = next(a)
        assert_equal(a.bounds()[1].value(), 0)


@fieldwise_init
struct _Negative(Copyable, LanePredicate, Movable):
    comptime dtype = DType.int32

    def matches[w: Int](self, x: SIMD[Self.dtype, w]) -> SIMD[DType.bool, w]:
        return x.lt(0)


def test_partial_drains_and_negative_stride() raises:
    var a = List[Int32]()
    for n in range(70):
        var refvals = replaced_if(ImmSpan(a), lambda x: x < 0, Int32(13))
        var expected = refvals.collect()
        var step = StridedView(ImmSpan(a), 2).reversed()
        comptime for w in [1, 2, 4, 8, 16, 32, 64]:
            var lane = transform_lanes[w](
                ImmSpan(a), ReplaceIf(_Negative(), Int32(13))
            )
            assert_equal(lane.collect(), expected)
            var back = transform_lanes[w](
                step, ReplaceIf(_Negative(), Int32(13))
            )
            for j in range(len(step)):
                assert_equal(next(back), expected[step.offset(j)])
            assert_equal(len(back.collect()), 0)
        a.append(Int32(n % 9 - 4))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
