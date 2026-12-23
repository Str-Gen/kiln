from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import BucketQueue
from lifetime_probe import LifetimeProbe


def _audit(q: BucketQueue[Int], live: Dict[Int, Int]) raises:
    assert_equal(len(q), len(live))
    var best = q.limit()
    for tag in live:
        best = min(best, live[tag])
    if live:
        assert_equal(q.peek_priority(), best)
    for l in range(len(q._levels)):
        ref bits = q._levels[l]
        for j in range(len(bits)):
            if l:
                assert_equal(bits.test(j), q._levels[l - 1]._words[j] != 0)
            else:
                assert_equal(bits.test(j), Bool(q._rows[j]))


def _take(mut q: BucketQueue[Int], mut live: Dict[Int, Int]) raises:
    var best = q.limit()
    var tag = Int.max
    for i in live:
        if live[i] < best or (live[i] == best and i < tag):
            best = live[i]
            tag = i
    assert_equal(q.peek_priority(), best)
    var entry = q.pop()
    assert_equal(entry.priority, best)
    assert_equal(entry.value, tag)
    _ = live.pop(tag)


def test_scan_model_with_repeated_and_decreasing_keys() raises:
    var q = BucketQueue[Int](193)
    var live = Dict[Int, Int]()
    var seed = UInt64(9601)
    for i in range(4096):
        seed = seed * 6364136223846793005 + 1442695040888963407
        if not live or seed >> 60 < 9:
            var k = Int(seed >> 32) % q.limit()
            q.push(k, i)
            live[i] = k
        else:
            _take(q, live)
        _audit(q, live)
    while live:
        _take(q, live)
    _audit(q, live)


def test_hierarchical_word_boundaries() raises:
    for limit in [1, 63, 64, 65, 127, 128, 129, 4095, 4096, 4097, 262145]:
        var q = BucketQueue[Int](limit)
        var live = Dict[Int, Int]()
        for k in [
            limit - 1,
            4096,
            4095,
            128,
            127,
            64,
            64,
            63,
            1,
            0,
            limit - 1,
            0,
        ]:
            if k < limit:
                var tag = len(live)
                live[tag] = k
                q.push(k, tag)
                _audit(q, live)
        while live:
            _take(q, live)
            _audit(q, live)


def test_empty_invalid_bounds_and_rollback() raises:
    for n in [Int.min, -1, Int.max]:
        with assert_raises():
            _ = BucketQueue[Int](n)
    for n in [0, 1, 65]:
        var q = BucketQueue[Int](n)
        with assert_raises():
            _ = q.pop()
        with assert_raises():
            _ = q.peek_priority()
        if n:
            q.push(n - 1, 8)
        for k in [-1, Int.min, n, Int.max]:
            with assert_raises():
                q.push(k, 9)
            assert_equal(len(q), Int(n > 0))
        if n:
            assert_equal(q.pop().value, 8)


def test_owned_fifo_and_destruction() raises:
    var d = ArcPointer(List[Int](length=1025, fill=0))
    var m = ArcPointer(0)
    var q = BucketQueue[LifetimeProbe](129)
    for i in range(1024):
        q.push(128, LifetimeProbe(i, d, m))
    for i in range(513):
        assert_equal(q.pop().value.id, i)
    with assert_raises():
        q.push(-1, LifetimeProbe(1024, d, m))
    _ = q^
    for x in d[]:
        assert_equal(x, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
