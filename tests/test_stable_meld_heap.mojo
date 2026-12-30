from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import StableMeldHeap
from lifetime_probe import LifetimeProbe

comptime Q = StableMeldHeap[Int]
comptime Model = List[Tuple[Int, Int]]


def _pop(mut h: Q, mut a: Model) raises:
    var best = 0
    for i in range(1, len(a)):
        if a[i][0] < a[best][0]:
            best = i
    var expected = a.pop(best)
    assert_equal(h.peek().priority, expected[0])
    assert_equal(h.peek().value, expected[1])
    var item = h.pop()
    assert_equal(item.priority, expected[0])
    assert_equal(item.value, expected[1])
    assert_equal(len(h), len(a))


def test_tagged_melds_and_pops() raises:
    var a = Q()
    var b = Q()
    var x = Model()
    var y = Model()
    var seed = UInt64(9501)
    for i in range(4096):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var priority = Int(seed >> 32) % 13 - 6
        var op = Int(seed >> 60)
        if op == 0:
            a.meld(b)
            x.extend(Span(y))
            y.clear()
        elif op == 1:
            b.meld(a)
            y.extend(Span(x))
            x.clear()
        elif op <= 4 and x:
            _pop(a, x)
        elif op <= 7 and y:
            _pop(b, y)
        elif op % 2:
            a.push(priority, i)
            x.append((priority, i))
        else:
            b.push(priority, i)
            y.append((priority, i))
        assert_equal(len(a), len(x))
        assert_equal(len(b), len(y))
    while x:
        _pop(a, x)
    while y:
        _pop(b, y)


def test_tagged_sorted_drain_and_all_rank_carries() raises:
    var q = Q()
    var sorted = Model()
    for i in range(257):
        var donor = Q()
        for j in range(i % 65):
            var p = 0 if j % 2 else (Int.max if j % 3 else Int.min)
            var tag = len(sorted)
            sorted.append((p, tag))
            donor.push(p, tag)
        q.meld(donor)
        assert_equal(len(donor), 0)
        donor.push(0, 0)
        assert_equal(donor.pop().value, 0)
    sort[stable=True](sorted)
    for expected in sorted:
        var item = q.pop()
        assert_equal(item.priority, expected[0])
        assert_equal(item.value, expected[1])


def test_empty_and_serial_overflow_preflight() raises:
    var a = Q()
    var b = Q()
    a.meld(b)
    with assert_raises():
        _ = a.peek()
    with assert_raises():
        _ = a.pop()
    a.push(0, 1)
    a._next = Int.max - 1
    a.push(-1, 2)
    b.push(-1, 3)
    with assert_raises():
        a.meld(b)
    with assert_raises():
        a.push(0, 4)
    assert_equal(len(a), 2)
    assert_equal(len(b), 1)
    assert_equal(a.pop().value, 2)
    assert_equal(a.pop().value, 1)
    a.meld(b)
    a.push(-1, 4)
    assert_equal(a.pop().value, 3)
    assert_equal(a.pop().value, 4)


def test_meld_transfers_without_payload_moves() raises:
    var d = ArcPointer(List[Int](length=1025, fill=0))
    var m = ArcPointer(0)
    var a = StableMeldHeap[LifetimeProbe]()
    var b = StableMeldHeap[LifetimeProbe]()
    for i in range(1024):
        if i % 2:
            a.push(1, LifetimeProbe(i, d, m))
        else:
            b.push(1, LifetimeProbe(i, d, m))
    var before = m[]
    a.meld(b)
    assert_equal(before, m[])
    assert_equal(len(b), 0)
    b.push(1, LifetimeProbe(1024, d, m))
    _ = b^
    assert_equal(d[][1024], 1)
    for j in range(513):
        var expected = 2 * j + 1 if j < 512 else 0
        assert_equal(a.pop().value.id, expected)
    _ = a^
    for count in d[]:
        assert_equal(count, 1)


def test_empty_receiver_high_first_rank() raises:
    for rank in [1, 2, 5, 11, 15]:
        var a = Q()
        var b = Q()
        for i in range(1 << rank):
            b.push(5, i)
        a.meld(b)
        for i in range(1 << rank):
            assert_equal(a.pop().value, i)
        assert_equal(len(a), 0)
        assert_equal(len(b), 0)


def test_textbook_names_and_cached_minimum() raises:
    var a = Q()
    var b = Q()
    for i in range(200):
        a.insert(100 - i // 2, i)
        # Ties keep the first of each equal pair on top.
        assert_equal(a.minimum().value, i // 2 * 2)
    b.insert(-1, 200)
    b.insert(1, 201)
    a.union(b)
    assert_equal(a.minimum().value, 200)
    assert_equal(a.extract_min().value, 200)
    # The receiver comes first among the two entries of priority 1.
    assert_equal(a.minimum().value, 198)
    with assert_raises():
        _ = b.minimum()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
