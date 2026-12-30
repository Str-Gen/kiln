from std.collections.binary_heap import BinaryHeap
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import RadixHeap
from lifetime_probe import LifetimeProbe


def _bucket(key: UInt64, last: UInt64) -> Int:
    var x = key ^ last
    var i = 0
    while x:
        x >>= 1
        i += 1
    return i


def _audit(h: RadixHeap[Int], live: Dict[Int, UInt64]) raises:
    var seen = Dict[Int, UInt64]()
    var best = UInt64.max
    for i in range(65):
        var least = UInt64.max
        for j in range(len(h._buckets[i])):
            least = min(least, h._buckets[i][j].priority)
        assert_equal(h._minima[i], least)
        if i:
            var bit = (h._occupied >> UInt64(i - 1)) & 1
            assert_equal(bit != 0, len(h._buckets[i]) != 0)
        for j in range(len(h._buckets[i])):
            ref item = h._buckets[i][j]
            assert_true(item.priority >= h.last())
            assert_equal(_bucket(item.priority, h.last()), i)
            assert_true(item.value not in seen)
            seen[item.value] = item.priority
            best = min(best, item.priority)
    assert_equal(len(seen), len(live))
    assert_equal(len(h), len(live))
    for k in live:
        assert_equal(seen[k], live[k])
    if len(h):
        assert_equal(h.peek_priority(), best)


def test_power_boundaries_and_work_bound() raises:
    var h = RadixHeap[Int]()
    var live = Dict[Int, UInt64]()
    var direct = BinaryHeap[UInt64]()
    for b in range(64):
        var x = UInt64(1) << UInt64(b)
        for k in [x - 1, x, x + 1, x, UInt64.max]:
            var j = len(live)
            h.push(k, j)
            live[j] = k
            direct.push(~k)
    var work = 0
    while len(direct):
        _audit(h, live)
        var expect = ~direct.pop()
        var b = _bucket(expect, h.last())
        var count = len(h._buckets[b]) if b else 0
        var item = h.pop()
        assert_equal(item.priority, expect)
        assert_equal(h.last(), expect)
        assert_equal(h.last_redistributed(), count)
        work += count
        assert_equal(live.pop(item.value), expect)
    assert_true(work <= 64 * 320)
    _audit(h, live)


def test_seeded_interleaving_and_rejected_insertions() raises:
    var h = RadixHeap[Int]()
    var model = BinaryHeap[UInt64]()
    var live = Dict[Int, UInt64]()
    var s = UInt64(9401)
    for i in range(1024):
        s = s * 6364136223846793005 + 1442695040888963407
        if not len(h) or s >> 60 < 9:
            var priority = h.last() + ((s >> 32) % 1024)
            h.push(priority, i)
            model.push(~priority)
            live[i] = priority
        else:
            var got = h.pop()
            assert_equal(got.priority, ~model.pop())
            assert_equal(live.pop(got.value), got.priority)
        if h.last() and i % 7 == 0:
            with assert_raises():
                h.push(h.last() - 1, -1)
        _audit(h, live)


def test_no_advance_on_peek_and_empty_epoch() raises:
    var h = RadixHeap[String]()
    with assert_raises():
        _ = h.peek_priority()
    with assert_raises():
        _ = h.pop()
    h.push(UInt64.max, "max")
    assert_equal(h.peek_priority(), UInt64.max)
    assert_equal(h.last(), UInt64(0))
    h.push(0, "zero")
    assert_equal(h.pop().value, String("zero"))
    assert_equal(h.pop().value, String("max"))
    with assert_raises():
        h.push(0, "stale")
    h.push(UInt64.max, "again")
    assert_equal(h.pop().value, String("again"))
    assert_equal(h.last_redistributed(), 0)


def test_move_only_redistribution() raises:
    var d = ArcPointer(List[Int](length=258, fill=0))
    var m = ArcPointer(0)
    var h = RadixHeap[LifetimeProbe]()
    for i in range(257):
        h.push(UInt64(256 + i), LifetimeProbe(i, d, m))
    for i in range(129):
        assert_equal(h.pop().value.id, i)
    with assert_raises():
        h.push(0, LifetimeProbe(257, d, m))
    _ = h^
    for n in d[]:
        assert_equal(n, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
