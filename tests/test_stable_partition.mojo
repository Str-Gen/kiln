"""Two independent filtered subsequences, stability and lifetimes."""
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import LanePredicate, stable_partition
from lifetime_probe import LifetimeProbe


@fieldwise_init
struct Even(LanePredicate):
    comptime dtype = DType.int

    def matches[width: Int](self, x: SIMD[.int, width]) -> SIMD[.bool, width]:
        return (x & 1).eq(0)


def _check(input: List[Int]) raises:
    var expected = List[Int]()
    for x in input:
        if x % 2 == 0:
            expected.append(x)
    var cut = len(expected)
    for x in input:
        if x % 2:
            expected.append(x)
    var actual = input.copy()
    var seen = List[Int]()

    def selected(x: Int) {mut seen} -> Bool:
        seen.append(x)
        return x % 2 == 0

    assert_equal(stable_partition(actual, selected), cut)
    assert_equal(seen, input)
    assert_equal(actual, expected)
    var sorted = input.copy()
    sort[stable=True](sorted, lambda x, y: (x & 1) < (y & 1))
    assert_equal(sorted, expected)
    comptime for w in [1, 2, 4, 8, 16]:
        var data: List[Int] = [-12]
        data.extend(input.copy())
        data.append(-13)
        assert_equal(
            stable_partition[w](Span(data)[1 : len(data) - 1], Even()), cut
        )
        assert_equal(data[0], -12)
        assert_equal(data[len(data) - 1], -13)
        for i in range(len(expected)):
            assert_equal(data[i + 1], expected[i])


def test_stable_partition_all_small_masks() raises:
    for size in range(13):
        for mask in range(1 << size):
            var entries = List[Int]()
            for i in range(size):
                entries.append(i * 2 + ((mask >> i) & 1))
            _check(entries)


def test_stable_partition_boundaries() raises:
    for n in [15, 16, 17, 31, 32, 33, 63, 64, 65, 257, 1025]:
        for m in [0, 1, n // 2, n - 1, n]:
            var entries = List[Int]()
            for i in range(n):
                entries.append(2 * i + Int(i < m))
            _check(entries)
            entries.reverse()
            _check(entries)


def test_stable_partition_move_only_work() raises:
    for n in [0, 1, 2, 3, 9, 127, 512]:
        var drops = ArcPointer[List[Int]](List[Int](length=n, fill=0))
        var moves = ArcPointer[Int](0)
        var a = List[LifetimeProbe](capacity=n)
        for i in range(n):
            a.append(LifetimeProbe(i, drops, moves))
        moves[] = 0
        var mid = stable_partition(a, lambda item: item.id % 3 == 0)
        assert_equal(mid, (n + 2) // 3)
        assert_true(moves[] <= 3 * n)
        var i = 0
        for group in [True, False]:
            for j in range(n):
                if (j % 3 == 0) == group:
                    assert_equal(a[i].id, j)
                    i += 1
        moves[] = 0
        assert_equal(stable_partition(a, lambda x: True), n)
        assert_equal(stable_partition(a, lambda x: False), 0)
        assert_equal(moves[], 0)
        assert_equal(drops[], List[Int](length=n, fill=0))
        a.clear()
        assert_equal(drops[], List[Int](length=n, fill=1))


@fieldwise_init
struct Large(LanePredicate):
    comptime dtype = DType.float32
    var cutoff: Float32

    def matches[
        width: Int
    ](self, x: SIMD[.float32, width]) -> SIMD[.bool, width]:
        return x.ge(self.cutoff)


def test_stable_partition_dynamic_threshold() raises:
    var data: List[Float32] = [1.5, 0.0, -3.0, 4.5, 2.0, 2.5, 3.0, 9.0, 7.0]
    var want: List[Float32] = [4.5, 2.0, 2.5, 3.0, 9.0, 7.0, 1.5, 0.0, -3.0]
    var n = stable_partition[8](data, Large(2.0))
    assert_equal(n, 6)
    assert_equal(data, want)


@fieldwise_init
struct Nonzero(LanePredicate):
    comptime dtype = DType.uint8

    def matches[width: Int](self, x: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        return x.ne(0)


def test_stable_partition_byte_blocks() raises:
    var input = List[UInt8]()
    for i in range(259):
        input.append(UInt8((i % 7) * (i % 13)))
    var want = input.copy()
    var n = stable_partition(want, lambda b: b != 0)
    comptime for width in [1, 4, 8, 16, 32, 64]:
        var got = input.copy()
        assert_equal(stable_partition[width](got, Nonzero()), n)
        assert_equal(got, want)


def test_stable_partition_delayed_buffer_and_scalar_tail() raises:
    for gap in [0, 1, 7, 8, 9, 16, 33, 72]:
        for suffix in [1, 2, 8, 9, 17]:
            var entries = List[Int]()
            for i in range(32 + gap + suffix):
                entries.append(i * 2 + Int(32 <= i and i < 32 + gap))
            _check(entries)
            var default_width = entries.copy()
            var cut = stable_partition(default_width, Even())
            assert_equal(cut, 32 + suffix)
            var reference = entries.copy()
            _ = stable_partition(reference, lambda x: (x & 1) == 0)
            assert_equal(default_width, reference)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
