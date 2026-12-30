"""Recover each expected component from a run of point and gap bits."""

from std.testing import assert_equal
from datastructures import ContinuousIntervalSet
from continuous_interval_model import policy


def check(s: ContinuousIntervalSet[Int], bits: Int) raises:
    var items = s.ranges()
    var tick = 0
    var i = 0
    while tick < 17:
        if not (bits & (1 << tick)):
            tick += 1
            continue
        var start = tick
        while tick < 17 and bits & (1 << tick):
            tick += 1
        var lo = (start // 2) * 2 - 8
        var hi = (tick // 2) * 2 - 8
        var flags = Int(start % 2 == 0) + 2 * (tick % 2)
        assert_equal(items[i].lower(), lo)
        assert_equal(items[i].upper(), hi)
        assert_equal(items[i].bounds(), policy(flags))
        i += 1
    assert_equal(i, len(items))
    assert_equal(len(s), i)
