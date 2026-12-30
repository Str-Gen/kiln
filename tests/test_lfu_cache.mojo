from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import LFUCache
from lifetime_probe import LifetimeProbe


def test_ties_and_admission() raises:
    with assert_raises():
        _ = LFUCache[Int, Int](-1)
    with assert_raises():
        _ = LFUCache[Int, Int](Int.max)
    var c = LFUCache[String, List[Int]](2)
    assert_equal(c.capacity(), 2)
    assert_false(c.victim())
    assert_false(c.put("a", [1]))
    assert_false(c.put("b", [2]))
    assert_true(c.touch("b"))
    var hit = c.get("a")
    hit.value()[0] = 9
    assert_equal(c.peek("a")[0], 1)
    assert_equal(c.victim().value(), "b")
    var old = c.put("c", [3])
    assert_equal(old.value().key, "b")
    assert_equal(old.value().value, [2])
    assert_equal(c.victim().value(), "c")
    _ = c.put("c", [4])
    assert_equal(c.frequency("c").value(), 2)
    assert_equal(c.victim().value(), "a")
    with assert_raises():
        _ = c.peek("b")
    assert_false(c.touch("b"))
    assert_equal(c.put("b", [5]).value().key, "a")
    assert_equal(c.frequency("b").value(), 1)


def _check_links(c: LFUCache[Int, Int]) raises -> Int:
    # Walk every bucket and return the number of linked residents.
    var seen = 0
    var before = 0
    var b = c._buckets[0].next
    while b:
        var bucket = c._buckets[b]
        assert_equal(bucket.prev, before)
        assert_true(bucket.count > c._buckets[before].count)
        var prev = -1
        var i = bucket.head
        assert_true(i >= 0)
        while i >= 0:
            assert_equal(c._slots[i].value().bucket, b)
            assert_equal(c._slots[i].value().prev, prev)
            seen += 1
            prev = i
            i = c._slots[i].value().next
        assert_equal(bucket.tail, prev)
        before = b
        b = bucket.next
    assert_equal(c._buckets[0].prev, before)
    # Buckets are recycled: at most one per slot plus the sentinel.
    assert_true(len(c._buckets) <= c.capacity() + 1)
    return seen


def _victim(freq: Dict[Int, Int], time: Dict[Int, Int]) raises -> Int:
    var best = -1
    for k in freq.keys():
        if (
            best < 0
            or freq[k] < freq[best]
            or (freq[k] == freq[best] and time[k] < time[best])
        ):
            best = k
    return best


def test_skew_updates() raises:
    var s = UInt64(401)
    for cap in [0, 1, 2, 17, 47]:
        var cache = LFUCache[Int, Int](cap)
        var values = Dict[Int, Int]()
        var freq = Dict[Int, Int]()
        var last = Dict[Int, Int]()
        for i in range(4096):
            s = s * 6364136223846793005 + 1442695040888963407
            var k = Int((s >> 32) % (UInt64(47) if i % 3 == 0 else UInt64(3)))
            var op = Int((s >> 16) % 4)
            if op < 2:
                var e = cache.put(k, i)
                assert_equal(Bool(e), k not in values and len(values) == cap)
                if not cap:
                    assert_equal(e.value().key, k)
                    assert_equal(e.value().value, i)
                else:
                    if e:
                        var v = _victim(freq, last)
                        assert_equal(e.value().key, v)
                        assert_equal(e.value().value, values.pop(v))
                        _ = last.pop(v)
                        _ = freq.pop(v)
                    if k not in values:
                        freq[k] = 0
                    values[k] = i
            elif op == 2:
                var got = cache.get(k)
                assert_equal(Bool(got), k in values)
                if got:
                    assert_equal(got.value(), values[k])
            else:
                assert_equal(cache.touch(k), k in values)
            if k in values:
                last[k] = i
                freq[k] += 1
            assert_equal(len(cache), len(values))
            assert_equal(_check_links(cache), len(values))
            assert_equal(len(cache._by_key), len(values))
            var victim = cache.victim()
            assert_equal(Bool(victim), len(values) != 0)
            if victim:
                assert_equal(victim.value(), _victim(freq, last))
            for key in values.keys():
                assert_equal(cache.peek(key), values[key])
                assert_equal(cache.frequency(key).value(), UInt64(freq[key]))


def test_error_atomicity() raises:
    var c = LFUCache[Int, Int](2)
    _ = c.put(1, 10)
    _ = c.put(2, 20)
    # Give key 1 its own bucket, then exhaust that bucket's counter.
    assert_true(c.touch(1))
    c._buckets[c._slots[0].value().bucket].count = UInt64.max
    c._next = 2
    with assert_raises():
        _ = c.touch(1)
    with assert_raises():
        _ = c.put(1, 11)
    assert_equal(c.peek(1), 10)
    assert_equal(c._next, 2)
    c._next = UInt64.max - 1
    assert_true(c.touch(2))
    with assert_raises():
        _ = c.put(3, 30)
    with assert_raises():
        _ = c.get(2)
    with assert_raises():
        _ = c.put(2, 21)
    assert_false(c.get(9))
    assert_false(c.touch(9))
    assert_equal(c.victim().value(), 2)
    assert_equal(c.frequency(1).value(), UInt64.max)
    assert_equal(c.frequency(2).value(), 2)
    assert_equal(c.peek(2), 20)
    assert_false(c.frequency(3))


def _own(d: ArcPointer[List[Int]]) raises:
    var moves = ArcPointer(0)
    var c = LFUCache[Int, LifetimeProbe](2)
    _ = c.put(1, LifetimeProbe(0, d, moves))
    _ = c.put(2, LifetimeProbe(1, d, moves))
    var before = moves[]
    for _ in range(512):
        assert_true(c.touch(2))
    assert_equal(moves[], before)
    var moved = c^
    var e = moved.put(3, LifetimeProbe(2, d, moves))
    assert_equal(d[][0], 0)
    assert_equal(e.value().value.id, 0)
    _ = moved.put(2, LifetimeProbe(3, d, moves))
    assert_equal(d[][1], 1)
    moved._next = UInt64.max
    with assert_raises():
        _ = moved.put(4, LifetimeProbe(4, d, moves))
    assert_equal(d[][4], 1)
    assert_equal(moved.peek(2).id, 3)


def test_lifetimes() raises:
    var d = ArcPointer(List[Int](length=5, fill=0))
    _own(d)
    for n in d[]:
        assert_equal(n, 1)


def test_bucket_chain() raises:
    # Counts 1..n, one bucket each, then collapse them all into one bucket.
    comptime n = 40
    var c = LFUCache[Int, Int](n)
    for k in range(n):
        _ = c.put(k, k)
        for _ in range(k):
            assert_true(c.touch(k))
    assert_equal(_check_links(c), n)
    assert_equal(len(c._buckets), n + 1)
    for k in range(n):
        for _ in range(n - k):
            assert_true(c.touch(k))
        assert_equal(c.frequency(k).value(), n + 1)
        _ = _check_links(c)
    # Equal counts leave in order of last use, but a new key goes first.
    assert_equal(c.victim().value(), 0)
    assert_equal(c.put(100, 0).value().key, 0)
    assert_equal(c.put(101, 0).value().key, 100)
    assert_true(c.touch(1))
    for _ in range(n):
        assert_true(c.touch(101))
    for k in range(2, n):
        # Each newcomer is itself the next victim.
        assert_equal(c.victim().value(), k)
        assert_true(c.touch(k))
        assert_equal(_check_links(c), n)
    assert_equal(c.victim().value(), 101)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
