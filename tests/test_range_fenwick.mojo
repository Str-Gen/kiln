from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import RangeFenwick


def _check(t: RangeFenwick, values: List[Int64]) raises:
    var n = len(values)
    assert_equal(len(t), n)
    for start in range(n + 1):
        var sum = Int64(0)
        for end in range(start, n + 1):
            assert_equal(t.range_sum(start, end), sum)
            if start == 0:
                assert_equal(t.prefix_sum(end), sum)
            if end < n:
                sum += values[end]
    # Directly unfold every stored dyadic block into signed first differences.
    for i in range(n):
        var change = Int64(0)
        var moment = Int64(0)
        for j in range(i & (i + 1), i + 1):
            var delta = values[j]
            if j:
                delta -= values[j - 1]
            change += delta
            moment += Int64(j) * delta
        assert_equal(t._changes[i], change)
        assert_equal(t._moments[i], moment)


def test_all_windows_and_copies() raises:
    _check(RangeFenwick(), [])
    for n in range(13):
        var model = List[Int64](
            length=n, fill_with=lambda i: Int64(i * i - 2 * n)
        )
        var tree = RangeFenwick(model)
        _check(tree, model)
        for l in range(n + 1):
            for r in range(l, n + 1):
                var change = Int64(13 * l - r * r)
                tree.add(l, r, change)
                for i in range(l, r):
                    model[i] += change
                _check(tree, model)
        var clone = tree.copy()
        tree.add(0, n, 3)
        _check(clone, model)
        var rebuilt = RangeFenwick(model)
        model.clear()
        assert_equal(clone._changes, rebuilt._changes)
        assert_equal(clone._moments, rebuilt._moments)


def test_long_replay() raises:
    var state = UInt64(6701)
    for n in [1, 2, 7, 8, 9, 65, 257, 4097]:
        var values = List[Int64](length=n, fill=0)
        var t = RangeFenwick(n)
        for k in range(2048):
            state = state * 6364136223846793005 + 1442695040888963407
            var a = Int(state >> 32) % (n + 1)
            var b = Int(state >> 16) % (n + 1)
            var l = min(a, b)
            var r = max(a, b)
            if k % 3:
                var d = Int64(state % 101) - 50
                t.add(l, r, d)
                for i in range(l, r):
                    values[i] += d
            else:
                var total = Int64(0)
                for i in range(l, r):
                    total += values[i]
                assert_equal(t.range_sum(l, r), total)
        for i in range(n):
            assert_equal(t.range_sum(i, i + 1), values[i])


def _reject(mut t: RangeFenwick, l: Int, r: Int, d: Int64) raises:
    var old = t.copy()
    with assert_raises():
        t.add(l, r, d)
    assert_equal(t._changes, old._changes)
    assert_equal(t._moments, old._moments)


def test_transaction_and_narrowing() raises:
    var t = RangeFenwick(8)
    var m = Int64.max
    _reject(t, 0, 1, Int64.min)
    _reject(t, 2, 8, m)
    _reject(t, 0, 7, m)
    t.add(0, 8, m)
    _reject(t, 0, 8, 1)
    _reject(t, 1, 8, 1)
    _reject(t, 2, 8, 1)
    # Both boundary paths later join a full cell. Their net change
    # fits even though applying the positive endpoint first would fail.
    t.add(2, 3, 1)
    assert_equal(t.range_sum(1, 2), m)
    assert_equal(t.range_sum(3, 4), m)
    with assert_raises():
        _ = t.range_sum(2, 3)
    with assert_raises():
        _ = t.prefix_sum(2)
    t.add(2, 3, -1)
    assert_equal(t.range_sum(7, 8), m)
    t.add(0, 8, -m)
    t.add(0, 8, Int64.min)
    assert_equal(t.range_sum(7, 8), Int64.min)
    _reject(t, 1, 8, -1)
    t.add(0, 8, m)
    t.add(0, 8, 1)
    _check(t, List[Int64](length=8, fill=0))
    t.add(3, 8, m // 3)
    _reject(t, 0, 2, -1)
    _reject(t, 3, 8, 1)
    assert_equal(t.range_sum(3, 6), 3 * (m // 3))


def test_bounds_and_construction() raises:
    var t = RangeFenwick(4)
    for i in range(5):
        t.add(i, i, Int64.min)
    for i in [Int.min, -1, 5, Int.max]:
        _reject(t, i, i, 0)
        with assert_raises():
            _ = t.prefix_sum(i)
        with assert_raises():
            _ = t.range_sum(0, i)
    _reject(t, 3, 2, 1)
    with assert_raises():
        _ = t.range_sum(3, 2)
    for count in [Int.min, -1, Int.max]:
        with assert_raises():
            _ = RangeFenwick(count)
    var bad: List[Int64] = [Int64.min, Int64.max]
    with assert_raises():
        _ = RangeFenwick(bad)
    var high: List[Int64] = [0, 0, Int64.max]
    with assert_raises():
        _ = RangeFenwick(high)
    var same: List[Int64] = [Int64.max, Int64.max, Int64.max, Int64.max]
    var copy = RangeFenwick(same)
    assert_equal(copy.range_sum(2, 3), Int64.max)


comptime W = SIMD[DType.int128, 1]


def _in_range(x: W) -> Bool:
    return x >= W(Int64.min) and x <= W(Int64.max)


def test_extreme_edits_against_wide_array() raises:
    var n = 7
    var t = RangeFenwick(n)
    var flat = List[W](length=n, fill=0)
    var deltas: List[Int64] = [
        Int64.min,
        Int64.max,
        0,
        1,
        -1,
        Int64.min // 3,
        Int64.max // 5,
        -9,
        17,
    ]
    var state = UInt64(6702)
    for _ in range(1024):
        state = state * 6364136223846793005 + 1442695040888963407
        var x = Int(state >> 32)
        var a = x % 8
        var b = (x >> 3) % 8
        var l = min(a, b)
        var r = max(a, b)
        var d = deltas[(x >> 6) % len(deltas)]
        var trial = flat.copy()
        for i in range(l, r):
            trial[i] += W(d)
        var ok = True
        if l != r:
            ok = _in_range(W(l) * W(d))
            if r < n:
                ok = ok and _in_range(-W(d)) and _in_range(-W(r) * W(d))
        for i in range(n):
            var sum = W(0)
            var moment = W(0)
            for j in range(i & (i + 1), i + 1):
                var change = trial[j]
                if j:
                    change -= trial[j - 1]
                sum += change
                moment += W(j) * change
            ok = ok and _in_range(sum) and _in_range(moment)
        if ok:
            t.add(l, r, d)
            flat = trial^
        else:
            _reject(t, l, r, d)
        for start in range(n):
            var expected = W(0)
            for end in range(start + 1, n + 1):
                expected += flat[end - 1]
                if _in_range(expected):
                    assert_equal(t.range_sum(start, end), Int64(expected))
                else:
                    with assert_raises():
                        _ = t.range_sum(start, end)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
