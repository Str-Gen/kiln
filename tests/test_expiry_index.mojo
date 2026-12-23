from std.memory import ArcPointer
from std.collections.binary_heap import BinaryHeap
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import ExpiryIndex


def test_order_and_clock() raises:
    var q = ExpiryIndex[String]()
    assert_false(q.next_deadline())
    assert_false(q.cancel("absent"))
    assert_equal(len(q.expire(3)), 0)
    assert_true(q.schedule("a", 9))
    assert_true(q.schedule("b", 9))
    assert_false(q.schedule("a", 9))
    assert_true(q.schedule("c", 2))
    assert_equal(q.next_deadline().value(), 2)
    with assert_raises():
        _ = q.expire(2)
    assert_equal(len(q), 3)
    assert_equal(q.now(), 3)
    assert_equal(q.expire(3), [String("c")])
    assert_true(q.schedule("c", 9))
    assert_true(q.cancel("c"))
    assert_false(q.deadline("c"))
    assert_equal(q.expire(9), [String("b"), String("a")])
    assert_equal(len(q.expire(9)), 0)
    assert_true(q.schedule("end", UInt64.max))
    assert_equal(len(q.expire(UInt64.max - 1)), 0)
    assert_equal(q.expire(UInt64.max), [String("end")])
    with assert_raises():
        _ = q.expire(0)
    assert_equal(q.now(), UInt64.max)


def test_scans() raises:
    var q = ExpiryIndex[Int]()
    var due = Dict[Int, Int]()
    var age = Dict[Int, Int]()
    var now = 0
    var s = UInt64(301)
    for i in range(6000):
        s = s * 6364136223846793005 + 1442695040888963407
        var k = Int((s >> 32) % 97)
        var at = now + Int((s >> 16) % 19)
        if s % 7 < 4:
            assert_equal(q.schedule(k, UInt64(at)), k not in due)
            due[k] = at
            age[k] = i
        elif s % 7 < 6:
            assert_equal(q.cancel(k), k in due)
            if k in due:
                _ = due.pop(k)
                _ = age.pop(k)
        else:
            now += Int((s >> 29) % 4)
            var expected = List[Int]()
            while True:
                var first = -1
                for j in due.keys():
                    if due[j] <= now and (
                        first < 0
                        or due[j] < due[first]
                        or (due[j] == due[first] and age[j] < age[first])
                    ):
                        first = j
                if first < 0:
                    break
                expected.append(first)
                _ = due.pop(first)
                _ = age.pop(first)
            assert_equal(q.expire(UInt64(now)), expected)
        assert_equal(q.now(), UInt64(now))
        assert_equal(len(q), len(due))
        assert_equal(len(q._heap), len(due))
        var best = UInt64.max
        for key in due.keys():
            best = min(best, UInt64(due[key]))
            assert_equal(q.deadline(key).value(), UInt64(due[key]))
        assert_equal(Bool(q.next_deadline()), len(due) != 0)
        if len(due):
            assert_equal(q.next_deadline().value(), best)


def test_heap_and_refresh_pressure() raises:
    var q = ExpiryIndex[Int]()
    var model = BinaryHeap[Int]()
    for i in range(2048):
        _ = q.schedule(i, 42)
    for i in range(24576):
        var key = i % 2048
        var at = (24576 - i) % 31
        assert_false(q.schedule(key, UInt64(at)))
        if i >= 24576 - 2048:
            model.push(-(at * 2048 + key))
    assert_equal(len(q._heap), 2048)
    var moved = q^
    var keys = moved.expire(UInt64.max)
    assert_equal(len(keys), 2048)
    for k in keys:
        assert_equal(k, (-model.pop()) % 2048)


def test_ticket_exhaustion() raises:
    var q = ExpiryIndex[Int]()
    _ = q.schedule(1, 7)
    q._next = UInt64.max - 1
    assert_true(q.schedule(2, 7))
    with assert_raises():
        _ = q.schedule(3, 0)
    with assert_raises():
        _ = q.schedule(1, 4)
    assert_equal(q.deadline(1).value(), 7)
    assert_equal(q.expire(7), [1, 2])
    assert_true(q.schedule(3, 7))
    assert_equal(q.expire(7), [3])


@fieldwise_init
struct _Key(Comparable, Copyable, Movable):
    var id: Int
    var tag: Int
    var calls: ArcPointer[Int]

    def __lt__(self, other: Self) -> Bool:
        self.calls[] += 1
        return self.id < other.id

    def __eq__(self, other: Self) -> Bool:
        return self.id == other.id and self.tag == other.tag


def test_equivalent_representatives_and_lookup_bound() raises:
    var calls = ArcPointer(0)
    var q = ExpiryIndex[_Key]()
    for i in range(4096):
        assert_true(q.schedule(_Key(i, 0, calls), UInt64(i + 100)))
    for i in range(0, 4096, 17):
        calls[] = 0
        assert_false(q.schedule(_Key(i, 1, calls), 0))
        # Two map descents at height <= 2*log2(n+1), plus equivalence.
        assert_true(calls[] <= 56)
    var due = q.expire(0)
    assert_equal(len(due), 241)
    for i in range(len(due)):
        assert_equal(due[i].id, i * 17)
        assert_equal(due[i].tag, 1)
    assert_equal(len(q), 4096 - 241)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
