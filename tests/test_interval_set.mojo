from std.testing import (
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
    TestSuite,
)
from datastructures import IntervalSet
from test_ordered_collections import audit


def check_model(intervals: IntervalSet[Int], model: List[Bool]) raises:
    assert_true(intervals.validate())
    var runs = intervals.ranges()
    var count = 0
    var i = 0
    while i < len(model):
        assert_equal(intervals.contains(i - 16), model[i])
        if not model[i]:
            i += 1
            continue
        var start = i
        while i < len(model) and model[i]:
            assert_true(intervals.contains(i - 16))
            i += 1
        assert_true(count < len(runs))
        assert_equal(runs[count].low, start - 16)
        assert_equal(runs[count].high, i - 16)
        count += 1
    assert_equal(len(intervals), count)
    assert_equal(len(runs), count)
    assert_false(intervals.contains(-17))
    assert_false(intervals.contains(16))
    for low in range(33):
        var covered = True
        var overlap = False
        for high in range(low, 33):
            assert_equal(intervals.covers(low - 16, high - 16), covered)
            assert_equal(intervals.overlaps(low - 16, high - 16), overlap)
            if high < 32:
                covered = covered and model[high]
                overlap = overlap or model[high]


def test_mixed_ranges() raises:
    var intervals = IntervalSet[Int]()
    var model = List[Bool](length=32, fill=False)
    var state = UInt64(20261001)
    for step in range(700):
        state = state * 6364136223846793005 + 1442695040888963407
        var low = Int((state >> 32) % 33)
        var high = Int((state >> 16) % 33)
        if high < low:
            swap(low, high)
        var added = state % 2 == 0
        if step % 101 == 0:
            intervals.clear()
            for i in range(32):
                model[i] = False
        else:
            if added:
                intervals.add(low - 16, high - 16)
            else:
                intervals.remove(low - 16, high - 16)
            for i in range(low, high):
                model[i] = added
        check_model(intervals, model)


def from_mask(mask: Int) raises -> IntervalSet[Int]:
    var result = IntervalSet[Int]()
    for i in range(5):
        if mask & (1 << i):
            result.add(i, i + 1)
    return result^


def check_mask(intervals: IntervalSet[Int], mask: Int) raises:
    assert_true(intervals.validate())
    for i in range(-1, 7):
        var expected = False
        if 0 <= i and i < 5:
            expected = (mask & (1 << i)) != 0
        assert_equal(intervals.contains(i), expected)


def test_exhaustive_set_algebra() raises:
    for a in range(32):
        var left = from_mask(a)
        for b in range(32):
            var right = from_mask(b)
            check_mask(left.union(right), a | b)
            check_mask(left.intersection(right), a & b)
            check_mask(left.difference(right), a & ~b)
            check_mask(left.symmetric_difference(right), a ^ b)
            check_mask(left, a)
            check_mask(right, b)
        check_mask(left.union(left), a)
        check_mask(left.intersection(left), a)
        check_mask(left.difference(left), 0)
        check_mask(left.symmetric_difference(left), 0)


def test_join_split_and_failures() raises:
    var intervals = IntervalSet[Int]()
    intervals.add(1, 3)
    intervals.add(5, 7)
    intervals.add(3, 5)
    assert_equal(len(intervals), 1)
    assert_true(intervals.covers(1, 7))
    intervals.add(2, 6)
    intervals.add(1, 7)
    intervals.remove(3, 5)
    assert_equal(len(intervals), 2)
    assert_false(intervals.overlaps(3, 5))
    assert_true(intervals.contains(5))
    assert_false(intervals.contains(7))
    intervals.add(100, 100)
    intervals.remove(2, 2)
    assert_true(intervals.covers(100, 100))
    assert_false(intervals.overlaps(2, 2))
    with assert_raises():
        intervals.add(9, 2)
    with assert_raises():
        intervals.remove(9, 2)
    with assert_raises():
        _ = intervals.covers(9, 2)
    with assert_raises():
        _ = intervals.overlaps(9, 2)
    assert_equal(len(intervals), 2)
    var copy = intervals.copy()
    var snapshot = intervals.ranges()
    snapshot[0].low = -99
    intervals.clear()
    assert_true(copy.contains(1))
    assert_false(copy.contains(-99))


def test_continuous_owned_and_extreme_endpoints() raises:
    var real = IntervalSet[Float64]()
    real.add(0.25, 0.5)
    real.add(0.5, 0.75)
    real.remove(0.375, 0.625)
    assert_equal(len(real), 2)
    assert_true(real.contains(0.25))
    assert_false(real.contains(0.375))
    assert_true(real.contains(0.625))
    assert_false(real.contains(0.75))
    var words = IntervalSet[String]()
    var low = String("apple")
    words.add(low, "pear")
    low += "changed"
    words.remove("banana", "orange")
    assert_true(words.contains("apple"))
    assert_false(words.contains("banana"))
    assert_true(words.contains("orange"))
    var copy = words.copy()
    words.clear()
    assert_equal(copy.ranges()[0].low, "apple")
    comptime MAX = ((1 << 62) - 1) * 2 + 1
    comptime MIN = -MAX - 1
    var extremes = IntervalSet[Int]()
    extremes.add(MIN, MAX)
    assert_true(extremes.contains(MIN))
    assert_false(extremes.contains(MAX))
    extremes.remove(-1, 1)
    assert_equal(extremes.ranges()[0].low, MIN)
    assert_equal(extremes.ranges()[1].high, MAX)


def check_cells(intervals: IntervalSet[Int], model: List[Bool]) raises:
    audit(intervals._ranges._tree)
    assert_true(intervals.validate())
    var ranges = intervals.ranges()
    var count = 0
    var i = 0
    while i < len(model):
        if not model[i]:
            i += 1
            continue
        var start = i
        while i < len(model) and model[i]:
            i += 1
        assert_equal(ranges[count].low, start)
        assert_equal(ranges[count].high, i)
        count += 1
    assert_equal(count, len(ranges))
    assert_equal(count, len(intervals))


def test_edits_across_many_ranges() raises:
    # Refragment often, then edit spans that join, drop or cut from none to
    # a hundred and more ranges.
    comptime N = 300
    var intervals = IntervalSet[Int]()
    var model = List[Bool](length=N, fill=False)
    var state = UInt64(99)
    for step in range(3000):
        state = state * 6364136223846793005 + 1442695040888963407
        var low = Int((state >> 32) % N)
        var width = 1 << Int((state >> 20) % 9)
        var high = min(N, low + Int((state >> 40) % UInt64(width + 1)))
        if step % 40 == 0:
            for i in range(N):
                model[i] = i % 2 == 0
                if model[i]:
                    intervals.add(i, i + 1)
                else:
                    intervals.remove(i, i + 1)
        elif (state >> 12) % 2:
            intervals.add(low, high)
            for i in range(low, high):
                model[i] = True
        else:
            intervals.remove(low, high)
            for i in range(low, high):
                model[i] = False
        check_cells(intervals, model)
        var some = False
        var every = True
        for i in range(low, high):
            some = some or model[i]
            every = every and model[i]
        assert_equal(intervals.overlaps(low, high), some)
        assert_equal(intervals.covers(low, high), every)
        if step % 10 == 1:
            var other = IntervalSet[Int]()
            other.add(low, high)
            other.add(N // 2, N // 2 + 40)
            var both = intervals.intersection(other)
            var only = intervals.difference(other)
            var any = intervals.union(other)
            var inside = model.copy()
            var outside = model.copy()
            var joined = model.copy()
            for i in range(N):
                var member = low <= i < high or N // 2 <= i < N // 2 + 40
                inside[i] = model[i] and member
                outside[i] = model[i] and not member
                joined[i] = model[i] or member
            check_cells(both, inside)
            check_cells(only, outside)
            check_cells(any, joined)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
