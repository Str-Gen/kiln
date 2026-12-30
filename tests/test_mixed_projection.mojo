"""Check typed selection and coverage against direct classification."""

from std.collections import Counter
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_raises,
)
from datastructures import (
    IntegerAxis,
    HistogramAxis,
    HistogramError,
    CategoryAxis,
    VariableAxis,
    MixedAxes,
    MixedHistogram,
    FlowBins,
    WeightedBins,
)


def test_typed_permutations_and_collisions() raises:
    for m in range(32):
        var a = Bool(m & 1)
        var b = Bool(m & 2)
        var c = Bool(m & 4)
        var d = Bool(m & 8)
        var e = Bool(m & 16)
        var h = MixedHistogram(
            MixedAxes(
                (
                    IntegerAxis(0, 3),
                    VariableAxis([0, 5, 11]),
                    CategoryAxis[String](["X", "Y"]),
                )
            ),
            [FlowBins(a, b), FlowBins(c, d), FlowBins(False, e)],
        )
        for x in range(-1, 4):
            for y in range(-1, 3):
                for z in range(3):
                    var tag = String("X" if z == 0 else "Y" if z == 1 else "Z")
                    var mass = UInt64(1 + (x + 1) * 12 + (y + 1) * 3 + z)
                    _ = h.fill((x, Float64(y * 6), tag^), mass)
        for inner in [False, True]:
            var zx = h.project[2, 0](inner=inner)
            var xy = h.project[0, 1](inner=inner)
            var yzx = h.project[1, 2, 0](inner=inner)
            var y_only = yzx.project[0]()
            var via = h.project[1](inner=inner)
            var first = Counter[Tuple[Int, Int]]()
            var second = Counter[Tuple[Int, Int]]()
            var total = 0
            for x in range(-Int(a), 3 + Int(b)):
                for y in range(-Int(c), 2 + Int(d)):
                    for z in range(2 + Int(e)):
                        var count = 1 + (x + 1) * 12 + (y + 1) * 3 + z
                        if inner and (
                            x < 0 or x >= 3 or y < 0 or y >= 2 or z == 2
                        ):
                            count = 0
                        first[(z, x)] += count
                        second[(x, y)] += count
                        total += count
                        assert_equal(Int(yzx.at([y, z, x])), count)
            for x in range(-Int(a), 3 + Int(b)):
                for z in range(2 + Int(e)):
                    assert_equal(Int(zx.at([z, x])), first[(z, x)])
                for y in range(-Int(c), 2 + Int(d)):
                    assert_equal(Int(xy.at([x, y])), second[(x, y)])
            for y in range(-Int(c), 2 + Int(d)):
                assert_equal(via.at([y]), y_only.at([y]))
            assert_equal(Int(via.total()), total)
            assert_equal(Int(zx.total()), total)
            assert_equal(zx.indices((String("Y"), 2)), [1, 2])
            assert_equal(yzx.indices((5.0, String("Z"), 0)), [1, 2, 0])
            assert_equal(zx.flows(1).underflow, a)
            assert_equal(zx.flows(0).overflow, e)
            assert_equal(zx.fill((String("Z"), 0)), e)
            assert_equal(zx.total(), UInt64(total + Int(e)))


def test_narrow_and_unaligned_rows() raises:
    for n in range(1, 35):
        var h = MixedHistogram(
            MixedAxes((IntegerAxis(-1, 3), IntegerAxis(0, n)))
        )
        for x in range(-2, 4):
            for y in range(-1, n + 1):
                _ = h.fill((x, y), UInt64(100 + 2 * x + y))
        for inner in [False, True]:
            comptime for w in [1, 2, 4, 8, 16]:
                var col = h.project[1, width=w](inner=inner)
                var row = h.project[0, width=w](inner=inner)
                var whole = h.project[0, 1, width=w](inner=inner)
                for y in range(-1, n + 1):
                    var mass = 0 if inner and (y < 0 or y == n) else (
                        101 + y
                    ) * (4 if inner else 6)
                    assert_equal(Int(col.at([y])), mass)
                assert_equal(row.total(), col.total())
                assert_equal(col.total(), whole.total())


def test_prior_windows_and_weights() raises:
    var a = MixedAxes(
        (IntegerAxis(0, 6), HistogramAxis(4, 0, 4), IntegerAxis(10, 14))
    )
    var h = MixedHistogram[*type_of(a).Axes, P=WeightedBins](a^)
    for i in range(-1, 7):
        _ = h.fill((i, 1.5, 12), Float64(i))
    var (s, _) = h.slice[0](1, 4)
    var p = s.project[2, 0, width=8]()
    assert_equal(p.bin_range(1), (1, 4))
    assert_equal(p.indices((13, 1)), [3, 0])
    assert_equal(p.at([2, -1]).sum_weights, -1.0)
    assert_equal(p.at([2, 3]).sum_weights, 15.0)
    var q = p.project[0](inner=True)
    assert_equal(q.at([2]).sum_weights, 6.0)
    assert_equal(q.at([2]).sum_squares, 14.0)
    assert_true(q.fill((12,), -2.0))
    assert_equal(q.at([2]).sum_weights, 4.0)
    assert_equal(p.total().sum_weights, 20.0)


def test_empty_source_and_oversize_projection() raises:
    var off = FlowBins(False, False)
    var h = MixedHistogram(
        MixedAxes((IntegerAxis(0, 5), CategoryAxis[Int]([]))), [off, off]
    )
    assert_equal(len(h.project[1]()), 0)
    assert_equal(len(h.project[0]()), 5)
    assert_equal(h.project[0]().total(), UInt64(0))
    var g = MixedHistogram(
        MixedAxes((IntegerAxis(0, 5), CategoryAxis[Int]([])))
    )
    _ = g.fill((0, 3))
    assert_equal(g.project[0]().total(), UInt64(1))
    assert_equal(g.project[0](inner=True).total(), UInt64(0))
    var huge = MixedHistogram(
        MixedAxes((IntegerAxis(0, Int.max - 2), CategoryAxis[Int]([]))),
        [off, off],
    )
    with assert_raises(error=HistogramError.storage_bounds):
        _ = huge.project[0]()


def test_singleton_prefix_and_rank_one() raises:
    var h = MixedHistogram(
        MixedAxes(
            (
                IntegerAxis(0, 5),
                IntegerAxis(7, 8),
                IntegerAxis(0, 2),
                IntegerAxis(1, 2),
                IntegerAxis(0, 9),
            )
        )
    )
    for i in range(5):
        for j in range(2):
            for k in range(9):
                _ = h.fill((i, 7, j, 1, k), UInt64(1 + 100 * i + 10 * j + k))
    var s = h.project[4, 0](inner=True)
    for i in range(5):
        for k in range(9):
            assert_equal(Int(s.at([k, i])), 12 + 200 * i + 2 * k)
    var y = s.project[0]()
    _ = y.fill((-1,), 7)
    assert_equal(y.project[0]().total(), h.total() + 7)
    assert_equal(y.project[0](inner=True).total(), h.total())


def test_checked_collision() raises:
    var h = MixedHistogram(MixedAxes((IntegerAxis(0, 4), IntegerAxis(0, 17))))
    _ = h.fill((0, 14), UInt64.max)
    _ = h.fill((1, 14))
    comptime for w in [1, 2, 4, 8, 16]:
        with assert_raises(error=HistogramError.count_overflow):
            _ = h.project[1, width=w]()
    assert_equal(h.at([0, 14]), UInt64.max)
    assert_equal(h.at([1, 14]), UInt64(1))
    var transposed = h.project[1, 0]()
    with assert_raises(error=HistogramError.count_overflow):
        _ = transposed.project[0]()


def test_collapsed_overflow_and_long_prefixes() raises:
    comptime for w in [1, 2, 4, 8, 16]:
        for offset in [1, w, 2 * w, 2 * w + 2]:
            var h = MixedHistogram(
                MixedAxes((IntegerAxis(0, 2), IntegerAxis(0, 2 * w + 3)))
            )
            _ = h.fill((0, 0), UInt64.max - 1)
            _ = h.fill((0, offset))
            var col = h.project[0, width=w]()
            assert_equal(col.at([0]), UInt64.max)
            _ = h.fill((0, offset))
            with assert_raises(error=HistogramError.count_overflow):
                _ = h.project[0, width=w]()
            assert_equal(h.at([0, offset]), UInt64(2))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
