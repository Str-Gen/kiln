from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import SplitIntervalMap
from test_ordered_collections import audit


def test_ledger() raises:
    var s = SplitIntervalMap()
    var value = List[Int](length=65, fill=0)
    var cut = List[Bool](length=66, fill=False)
    var state = UInt64(41)
    for i in range(1500):
        state = state * 6364136223846793005 + 1442695040888963407
        var a = Int((state >> 8) % 65)
        var b = Int((state >> 32) % 65)
        var lo = min(a, b)
        var hi = max(a, b)
        var clear = i % 5 == 1
        var delta = Int(state % 5) - 2
        if clear:
            s.erase(lo, hi)
        else:
            s.add(lo, hi, delta)
        if lo < hi and (clear or delta != 0):
            cut[lo] = True
            cut[hi] = True
            for j in range(lo, hi):
                value[j] = 0 if clear else value[j] + delta
            for j in range(65):
                if not value[j] and (not j or not value[j - 1]):
                    cut[j] = False
        var rows = s.segments()
        var at = 0
        for j in range(65):
            assert_equal(s.get(j), value[j])
            if value[j] and cut[j]:
                assert_equal(rows[at].low, j)
                assert_equal(rows[at].value, value[j])
                var end = j + 1
                while value[end] and not cut[end]:
                    end += 1
                assert_equal(rows[at].high, end)
                at += 1
        assert_equal(at, len(rows))
    with assert_raises():
        s.add(4, 3, 1)


def test_checked() raises:
    var m = SplitIntervalMap()
    m.add(1, 2, Int.max)
    m.add(2, 3, Int.min)
    with assert_raises():
        m.add(0, 4, 1)
    with assert_raises():
        m.add(0, 4, -1)
    assert_equal(m.get(1), Int.max)
    assert_equal(m.get(2), Int.min)
    assert_equal(len(m), 2)


def test_many_pieces() raises:
    # Pieces never join, so one edit can meet hundreds of them.
    comptime N = 200
    var s = SplitIntervalMap()
    for step in range(3):
        for i in range(step % 2, N, 2):
            s.add(i, i + 1, 1)
        s.add(0, N, 1)
        assert_equal(len(s), N)
        audit(s._map._segments._tree)
        var rows = s.segments()
        for i in range(N):
            assert_equal(rows[i].low, i)
            assert_equal(rows[i].high, i + 1)
        s.erase(10, N - 10 + step)
        assert_equal(len(s), 20 - step)
        audit(s._map._segments._tree)
        s.erase(-5, N)
        assert_equal(len(s), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
