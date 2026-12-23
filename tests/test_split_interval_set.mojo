from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import SplitIntervalSet


def test_ledger() raises:
    var s = SplitIntervalSet()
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
        var delta = 1
        if clear:
            s.remove(lo, hi)
        else:
            s.add(lo, hi)
        if lo < hi and (clear or delta != 0):
            cut[lo] = True
            cut[hi] = True
            for j in range(lo, hi):
                value[j] = 0 if clear else 1
            for j in range(65):
                if not value[j] and (not j or not value[j - 1]):
                    cut[j] = False
        var rows = s.segments()
        var at = 0
        for j in range(65):
            assert_equal(Int(s.contains(j)), value[j])
            if value[j] and cut[j]:
                assert_equal(rows[at].low, j)

                var end = j + 1
                while value[end] and not cut[end]:
                    end += 1
                assert_equal(rows[at].high, end)
                at += 1
        assert_equal(at, len(rows))
    with assert_raises():
        s.add(4, 3)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
