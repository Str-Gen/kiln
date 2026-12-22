from std.memory import ArcPointer
from std.testing import TestSuite, assert_true, assert_equal
from datastructures import MapTransfer, OrderedMap
from test_ordered_collections import audit, Record


def _check(m: OrderedMap[Int, Int], d: Dict[Int, Int]) raises:
    audit(m._tree)
    assert_equal(len(m), len(d))
    var keys = List[Int]()
    for k in d.keys():
        keys.append(k)
    sort(keys)
    var rows = m.entries()
    for i in range(len(keys)):
        assert_equal(rows[i].key, keys[i])
        assert_equal(rows[i].value, d[keys[i]])


def _step(
    mut a: OrderedMap[Int, Int],
    mut b: OrderedMap[Int, Int],
    mut left: Dict[Int, Int],
    mut right: Dict[Int, Int],
    k: Int,
) raises:
    var old = a._find(k)
    var other = b._find(k)
    var outcome = a.transfer_to(k, b)
    if k not in left:
        assert_equal(outcome, MapTransfer.missing)
        assert_true(b._find(k) == other)
    elif k in right:
        assert_equal(outcome, MapTransfer.conflict)
        assert_true(a._find(k) == old and b._find(k) == other)
    else:
        assert_equal(outcome, MapTransfer.moved)
        assert_true(b._find(k) == old)
        right[k] = left.pop(k)
    _check(a, left)
    _check(b, right)


def test_two_dicts() raises:
    var a = OrderedMap[Int, Int]()
    var b = OrderedMap[Int, Int]()
    var left = Dict[Int, Int]()
    var right = Dict[Int, Int]()
    _step(a, b, left, right, 0)
    var state = UInt64(1101)
    for i in range(5000):
        state = state * 6364136223846793005 + 1442695040888963407
        var k = Int((state >> 32) % 61) - 30
        var op = Int((state >> 24) % 10)
        if op == 0:
            _ = a.insert_or_assign(k, i)
            left[k] = i
        elif op == 1:
            _ = b.insert_or_assign(k, -i)
            right[k] = -i
        elif op == 2:
            if a.remove(k):
                _ = left.pop(k)
        elif op == 3:
            if b.remove(k):
                _ = right.pop(k)
        if op % 2 == 0:
            _step(a, b, left, right, k)
        else:
            _step(b, a, right, left, k)


def test_all_seven_key_root_drains() raises:
    for code in range(5040):
        var a = OrderedMap[Int, Int]()
        var b = OrderedMap[Int, Int]()
        var left = Dict[Int, Int]()
        var right = Dict[Int, Int]()
        var keys: List[Int] = [0, 1, 2, 3, 4, 5, 6]
        var rest = code
        for width in range(7, 0, -1):
            var k = keys.pop(rest % width)
            rest //= width
            _ = a.insert_or_assign(k, k + 1)
            left[k] = k + 1
        while len(a):
            var k = a._tree._node(a._tree._root)[].key.key
            _step(a, b, left, right, k)


@fieldwise_init
struct _Probe(Copyable, Movable):
    var id: Int
    var events: ArcPointer[List[Int]]

    def __init__(out self, *, copy: Self):
        self.id = copy.id
        self.events = copy.events
        self.events[][0] += 1

    def __init__(out self, *, deinit move: Self):
        self.id = move.id
        self.events = move.events^
        self.events[][1] += 1

    def __deinit__(deinit self):
        self.events[][2 + self.id] += 1


def test_no_element_operations() raises:
    var a = OrderedMap[Record, _Probe]()
    var b = OrderedMap[Record, _Probe]()
    var c = ArcPointer(List[Int](length=10, fill=0))
    for k in [3, 1, 5, 0, 2, 4, 6]:
        _ = a.insert_or_assign(Record(k, "source"), _Probe(k, c))
    _ = b.insert_or_assign(Record(1, "destination"), _Probe(7, c))
    c[][1] = 0
    var key = Record(3, "query")
    var before = a._find(key)
    var successor = a._find(Record(4, ""))
    assert_equal(a.transfer_to(key, b), MapTransfer.moved)
    assert_true(b._find(key) == before)
    assert_true(a._find(Record(4, "")) == successor)
    assert_equal(b._tree._node(before)[].key.key.payload, "source")
    assert_equal(a.transfer_to(key, b), MapTransfer.missing)
    assert_equal(a.transfer_to(Record(1, "query"), b), MapTransfer.conflict)
    assert_equal(c[], List[Int](length=10, fill=0))
    a.clear()
    assert_equal(c[], [0, 0, 1, 1, 1, 0, 1, 1, 1, 0])
    b.clear()
    assert_equal(c[], [0, 0, 1, 1, 1, 1, 1, 1, 1, 1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
