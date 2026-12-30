from std.collections.binary_heap import BinaryHeap
from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_true,
    assert_false,
    assert_raises,
    assert_equal,
)
from datastructures import AddressableFibonacciHeap, SlotKey
from lifetime_probe import LifetimeProbe


def _less(a: Int, b: Int) -> Bool:
    return a < b


def _more(a: Int, b: Int) -> Bool:
    return a > b


def _by_id(a: LifetimeProbe, b: LifetimeProbe) -> Bool:
    return a.id < b.id


comptime Heap = AddressableFibonacciHeap[Int, _less]


def test_empty_and_invalid_keys() raises:
    var a = Heap()
    var b = Heap()
    with assert_raises():
        _ = a.peek()
    with assert_raises():
        _ = a.pop()
    var key = a.push(50)
    var foreign = b.push(50)
    with assert_raises():
        _ = a[foreign]
    with assert_raises():
        a.increase(foreign, 5)
    with assert_raises():
        _ = a.erase(foreign)
    with assert_raises():
        a.increase(key, 51)
    assert_equal(a[key], 50)
    a.increase(key, 50)
    assert_equal(a.pop(), 50)
    var current = a.push(60)
    assert_false(a.contains(key))
    with assert_raises():
        _ = a[key]
    with assert_raises():
        a.increase(key, -5)
    with assert_raises():
        _ = a.erase(key)
    var moved = a^
    assert_true(moved.contains(current))
    assert_equal(moved.erase(current), 60)
    moved.validate()
    b.validate()


def test_max_order_and_ties() raises:
    var h = AddressableFibonacciHeap[Int, _more]()
    var model = BinaryHeap[Int]()
    for i in range(1200):
        var v = (i * 17) % 137
        var k = h.push(v)
        if i % 5 == 1:
            h.increase(k, v + 5)
            v += 5
        model.push(v)
        if i % 4 == 0:
            assert_equal(h.pop(), model.pop())
    h.validate()
    while len(h):
        assert_equal(h.peek(), model.peek())
        assert_equal(h.pop(), model.pop())
    h.validate()


def test_mark_and_cascade() raises:
    var h = Heap()
    var keys = List[SlotKey]()
    for i in range(257):
        keys.append(h.push(i))
    assert_equal(h.pop(), 0)
    h.validate()
    # Find a chain of three internal non-roots. The first child in each
    # list has greatest degree in this uncut binomial tree.
    var root = h._top
    var a = h._node(root).child
    var b = h._node(a).child
    var c = h._node(b).child
    var cut_a = h._node(b).next
    var cut_b = h._node(c).next
    var cut_c = h._node(c).child
    var again = h._node(cut_c).next
    assert_true(again >= 0)
    h.increase(keys[cut_a], -1)
    h.increase(keys[cut_b], -2)
    h.increase(keys[cut_c], -3)
    h.validate()
    for i in [a, b, c]:
        assert_true(h._node(i).marked)
    h.increase(keys[again], -4)
    h.validate()
    for i in [a, b, c, again]:
        assert_equal(h._node(i).parent, -1)
        assert_false(h._node(i).marked)
    for i in range(-4, 0):
        assert_equal(h.pop(), i)
        h.validate()
    var last = 0
    while len(h):
        var v = h.pop()
        assert_true(v > last)
        last = v
    h.validate()


def test_dictionary_model() raises:
    var h = Heap()
    var keys = List[SlotKey]()
    var values = Dict[Int, Int]()
    var seed = UInt64(59133)
    for step in range(4096):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var op = Int(seed >> 60)
        if len(values) == 0 or op < 6:
            # Distinct residues identify the popped key even after decreases.
            var id = len(keys)
            var v = (Int((seed >> 21) % 257)) * 4096 + id
            keys.append(h.push(v))
            values[id] = v
        elif op < 12:
            var id = Int((seed >> 8) % UInt64(len(keys)))
            while id not in values:
                id = (id + 1) % len(keys)
            if op < 10:
                var new = values[id] - 4096 * (1 + step % 10)
                h.increase(keys[id], new)
                values[id] = new
            else:
                assert_equal(h.erase(keys[id]), values.pop(id))
                assert_false(h.contains(keys[id]))
        else:
            var top = Int.max
            for k in values:
                top = min(top, values[k])
            assert_equal(h.pop(), top)
            var id = top % 4096
            assert_equal(values.pop(id), top)
            assert_false(h.contains(keys[id]))
        h.validate()
        assert_equal(len(h), len(values))
        var top = Int.max
        for id in values:
            assert_true(h.contains(keys[id]))
            assert_equal(h[keys[id]], values[id])
            top = min(top, values[id])
        if len(h):
            assert_equal(h.peek(), top)


def test_move_only_replacements() raises:
    var drops = ArcPointer(List[Int](length=301, fill=0))
    var moves = ArcPointer(0)
    var h = AddressableFibonacciHeap[LifetimeProbe, _by_id]()
    var keys = List[SlotKey]()
    for i in range(100, 300):
        keys.append(h.push(LifetimeProbe(i, drops, moves)))
    assert_equal(h.pop().id, 100)
    for i in range(100):
        h.increase(keys[100 + i], LifetimeProbe(i, drops, moves))
        assert_equal(drops[][200 + i], 1)
        assert_equal(h[keys[100 + i]].id, i)
    with assert_raises():
        h.increase(keys[100], LifetimeProbe(300, drops, moves))
    assert_equal(drops[][300], 1)
    assert_equal(h.peek().id, 0)
    h.validate()
    assert_equal(h.erase(keys[100]).id, 0)
    _ = h^
    for v in drops[]:
        assert_equal(v, 1)


def test_reject_broken_links() raises:
    var h = Heap()
    for i in range(9):
        _ = h.push(i)
    _ = h.pop()
    var root = h._top
    var child = h._node(root).child
    var next = h._node(child).next
    h._node(root).marked = True
    with assert_raises():
        h.validate()
    h._node(root).marked = False
    h._node(child).parent = -1
    with assert_raises():
        h.validate()
    h._node(child).parent = root
    h._node(root).degree -= 1
    with assert_raises():
        h.validate()
    h._node(root).degree += 1
    h._node(child).next = child
    with assert_raises():
        h.validate()
    h._node(child).next = next
    h._node(child).value = -1
    with assert_raises():
        h.validate()
    h._node(child).value = 100
    with assert_raises():
        h.validate()


def test_textbook_names() raises:
    var h = Heap()
    var a = h.insert(7)
    var b = h.insert(9)
    var c = h.insert(5)
    h.decrease_key(b, 3)
    assert_equal(h.minimum(), 3)
    with assert_raises():
        h.decrease_key(a, 8)
    assert_equal(h.delete(c), 5)
    assert_equal(h.extract_min(), 3)
    assert_equal(h.extract_min(), 7)
    with assert_raises():
        _ = h.extract_min()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
