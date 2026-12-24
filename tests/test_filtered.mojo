"""Ordered, lazy and fused selection over owned and borrowed inputs."""
from std.collections import ImmSpan
from std.iter import filter, Iterator, IterableOwned, StopIteration
from std.memory import ArcPointer, bitcast
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import filtered, filter_lanes, LanePredicate, StridedView
from lifetime_probe import LifetimeProbe


def test_captured_partial_and_chained() raises:
    var values: List[Int] = [0, 3, 1, 4, 7, 6, 5, 8, 9]
    var visited = List[Int]()
    var cut = 4

    def large(v: Int) {cut, mut visited} -> Bool:
        visited.append(v)
        return v >= cut

    def even(v: Int) -> Bool:
        return v % 2 == 0

    var a = filtered(values, large^)
    var it = filtered(a^, even)
    assert_equal(next(it), 4)
    assert_equal(next(it), 6)
    var want: List[Int] = [0, 3, 1, 4, 7, 6]
    assert_equal(visited, want)
    var unused = filtered(values, even)
    assert_equal(unused.bounds()[0], 0)
    assert_equal(unused.bounds()[1].value(), len(values))
    assert_equal(values[0], 0)


@fieldwise_init
struct _Resumes(IterableOwned, Iterator, Movable):
    comptime IteratorOwnedType = Self
    comptime Element = Int
    var calls: ArcPointer[Int]

    def __iter__(var self) -> Self:
        return self^

    def __next__(mut self) raises StopIteration -> Int:
        self.calls[] += 1
        if self.calls[] == 4:
            raise StopIteration()
        return self.calls[]


def test_first_stop_is_final() raises:
    var calls = ArcPointer[Int](0)
    var it = filtered(_Resumes(calls), lambda x: x >= 2)
    assert_equal(calls[], 0)
    assert_equal(next(it), 2)
    assert_equal(calls[], 2)
    assert_equal(next(it), 3)
    for _ in range(3):
        with assert_raises():
            _ = next(it)
        assert_equal(it.bounds()[0], 0)
        assert_equal(it.bounds()[1].value(), 0)
    assert_equal(calls[], 4)


def _pull_some(destroyed: ArcPointer[List[Int]]) raises:
    var moves = ArcPointer[Int](0)
    var values = List[LifetimeProbe]()
    for i in range(len(destroyed[])):
        values.append(LifetimeProbe(i, destroyed, moves))
    var it = filtered(values^, lambda x: x.id % 3 == 2)
    var a = next(it)
    var b = next(it)
    assert_equal(a.id, 2)
    assert_equal(b.id, 5)


def test_move_only_rejection_and_early_drop() raises:
    var counts = ArcPointer[List[Int]](List[Int](length=17, fill=0))
    _pull_some(counts)
    for value in counts[]:
        assert_equal(value, 1)


@fieldwise_init
struct _Window(LanePredicate):
    comptime dtype = DType.int
    var lower: Int
    var upper: Int

    def matches[w: Int](self, x: SIMD[.int, w]) -> SIMD[.bool, w]:
        return x.ge(self.lower) & x.lt(self.upper)


def test_native_filter_and_lane_masks() raises:
    var data: List[Int] = [-111]
    for n in range(132):
        var x = ImmSpan(data)[1:]
        for mode in range(4):
            var low = -30 if mode == 0 else 31 if mode == 1 else -3
            var high = 31 if mode < 2 else -2 if mode == 2 else 17

            def check(z: Int) {low, high} -> Bool:
                return low <= z and z < high

            var expected = List[Int]()
            for value in filter(x, check):
                expected.append(value)
            var scalar = List[Int]()
            for v in filtered(x, check):
                scalar.append(v)
            assert_equal(scalar, expected)
            comptime for w in [1, 2, 4, 8, 16, 32, 64]:
                var it = filter_lanes[w](x, _Window(low, high))
                var remaining = len(expected)
                for v in expected:
                    var (lower, upper) = it.bounds()
                    assert_equal(
                        lower <= remaining and remaining <= upper.value(), True
                    )
                    assert_equal(next(it), v)
                    remaining -= 1
                for _ in range(2):
                    with assert_raises():
                        _ = next(it)
                    assert_equal(it.bounds()[1].value(), 0)
        data.append((n * 29 + 7) % 61 - 30)


def test_draining_after_partial_consumption() raises:
    for gap in [1, 2, 5, 65]:
        for n in [0, 1, 3, 7, 63, 64, 65, 257]:
            var x = List[Int]()
            var expected = List[Int]()
            for i in range(n):
                x.append(i % gap)
                if i % gap == 0:
                    expected.append(0)
            comptime for w in [1, 2, 4, 8, 16, 32, 64]:
                for skip in [0, 1, 3, 7, 15, 63, n]:
                    var it = filter_lanes[w](ImmSpan(x), _Window(0, 1))
                    var start = min(skip, len(expected))
                    for _ in range(start):
                        assert_equal(next(it), 0)
                    assert_equal(it.collect(), expected[start:])
                    assert_equal(len(it.collect()), 0)
                    with assert_raises():
                        _ = next(it)
                var empty = filter_lanes[w](ImmSpan(x), _Window(70, 90))
                assert_equal(len(empty.collect()), 0)


def test_composed_stride() raises:
    var data = List[Int]()
    for i in range(514):
        data.append(i % 37 - 18)
    for step in [1, 2, 3, 5, 16, Int.max]:
        var view = StridedView[Int, _](ImmSpan(data), step, start=1)
        var a = List[Int]()
        for value in filtered(view, lambda v: v < 7 and v >= -8):
            a.append(value)
        comptime for w in [1, 2, 4, 8, 16]:
            var b = List[Int]()
            for value in filter_lanes[w](view, _Window(-8, 7)):
                b.append(value)
            assert_equal(a, b)
            var bulk = filter_lanes[w](view, _Window(-8, 7))
            assert_equal(bulk.collect(), a)


@fieldwise_init
struct _Near[dt: DType](LanePredicate):
    comptime dtype = Self.dt
    var ceiling: Scalar[Self.dt]

    def matches[w: Int](self, x: SIMD[Self.dt, w]) -> SIMD[.bool, w]:
        return x.lt(self.ceiling)


def test_partial_mask_storage() raises:
    comptime for dt in [DType.uint8, DType.int16, DType.float32, DType.float64]:
        var data = List[Scalar[dt]]()
        for i in range(267):
            data.append(Scalar[dt]((i * 71) % 251))
        for t in [1, 64, 127, 249, 251]:
            var policy = _Near[dt](Scalar[dt](t))
            var x = ImmSpan(data)[1:]
            var expected = List[Scalar[dt]]()
            for v in x:
                if v < policy.ceiling:
                    expected.append(v)
            comptime for w in [1, 4, 8, 64]:
                var it = filter_lanes[w](x, _Near[dt](policy.ceiling))
                assert_equal(it.collect(), expected)


@fieldwise_init
struct _Odd[dt: DType](Copyable, LanePredicate):
    comptime dtype = Self.dt

    def matches[w: Int](self, x: SIMD[Self.dt, w]) -> SIMD[.bool, w]:
        return (bitcast[.uint8](x) & 1).ne(0)


def test_all_byte_selections() raises:
    comptime for d in [DType.uint8, DType.int8]:
        var data = List[Scalar[d]](length=32, fill=0)
        data[0] = 1
        var expected = List[Scalar[d]](capacity=17)
        for mask in range(1 << 16):
            expected.clear()
            expected.append(1)
            for i in range(16):
                # The first full group keeps just lane zero. After
                # pulling that byte, collect encounters this exact mask.
                var bit = (mask >> i) & 1
                var value = bitcast[d](UInt8(16 * i + bit))
                data[i + 16] = value
                if bit:
                    expected.append(value)
            var it = filter_lanes[16](ImmSpan(data)[:32], _Odd[d]())
            assert_equal(it.collect(), expected)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
