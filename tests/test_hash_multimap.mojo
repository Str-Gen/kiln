"""Match a dictionary of lists and check group ownership at every width."""

from std.hash import Hasher
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import HashMap, HashMultiMap


def _cluster(key: Int) -> UInt64:
    return UInt64.max


def _mixed(key: Int) -> UInt64:
    return UInt64(key) * 11400714819323198485


def _trace[width: Int, digest: def(Int) thin -> UInt64]() raises:
    var actual = HashMultiMap[Int, Int, digest, width]()
    var model = Dict[Int, List[Int]]()
    var total = 0
    var state = UInt64(17497)
    for i in range(5000):
        state = state * 6364136223846793005 + 1442695040888963407
        var k = Int((state >> 29) % 97)
        var v = Int((state >> 52) % 9)
        var op = Int(state >> 60)
        if i == 2051:
            actual.clear()
            model.clear()
            total = 0
        elif op < 10:
            actual.insert(k, v)
            model.setdefault(k, List[Int]()).append(v)
            total += 1
        elif op < 12:
            var got = actual.pop(k)
            if k in model:
                assert_equal(got, Optional[Int](model[k].pop()))
                if not model[k]:
                    _ = model.pop(k)
                total -= 1
            else:
                assert_true(not got)
        elif op < 14:
            var group = model.pop(k, List[Int]())
            total -= len(group)
            if op == 12:
                assert_equal(actual.pop_all(k), group)
            else:
                assert_equal(actual.erase_all(k), len(group))
        var key = k if i % 4 else (i % 97)
        assert_equal(len(actual), total)
        assert_equal(actual.distinct(), len(model))
        assert_equal(key in actual, key in model)
        var expected = model.get(key, List[Int]())
        assert_equal(actual.count(key), len(expected))
        var view = actual.values(key)
        assert_equal(len(view), len(expected))
        for j in range(len(expected)):
            assert_equal(view[j], expected[j])
    var keys = actual.keys()
    assert_equal(len(keys), len(model))
    for k in keys:
        assert_equal(actual.pop_all(k), model.pop(k))
    assert_equal(len(actual), 0)
    assert_equal(len(model), 0)


def test_dict_of_lists() raises:
    comptime for width in [1, 8, 16, 32, 64]:
        _trace[width, _mixed]()
        _trace[width, _cluster]()


def test_empty_and_repeated() raises:
    var m = HashMultiMap[String, String, probe_width=16]()
    assert_equal(len(m.values("k")), 0)
    assert_equal(len(m.pop_all("k")), 0)
    assert_equal(m.erase_all("k"), 0)
    assert_true(not m.pop("k"))
    for i in range(4097):
        m.insert("k", String(i % 3))
    var twin = m.copy()
    var detached = m.pop_all("k")
    assert_equal(len(detached), 4097)
    detached[0] = "changed"
    m.insert("k", "after")
    assert_equal(twin.values("k")[0], "0")
    assert_equal(m.values("k")[0], "after")
    for i in range(4097):
        assert_equal(twin.pop("k"), Optional[String](String((4096 - i) % 3)))
    assert_true("k" not in twin)
    assert_equal(twin.distinct(), 0)
    m.clear()
    assert_equal(detached[4096], "1")


@fieldwise_init
struct _Key(Copyable, Equatable, Hashable, Movable):
    var rank: Int
    var name: String
    var digests: ArcPointer[Int]

    def __eq__(self, other: Self) -> Bool:
        return self.rank == other.rank

    def __hash__(self, mut hasher: Some[Hasher]):
        self.rank.__hash__(hasher)


def _digest(k: _Key) -> UInt64:
    k.digests[] += 1
    return UInt64(k.rank)


def test_first_key_and_one_probe() raises:
    var calls = ArcPointer(0)
    var m = HashMultiMap[_Key, List[Int], _digest, 8]()
    m.insert(_Key(7, "first", calls), [11])
    calls[] = 0
    m.insert(_Key(7, "second", calls), [22])
    assert_equal(calls[], 1)
    var keys = m.keys()
    assert_equal(len(keys), 1)
    assert_equal(keys[0].name, "first")
    keys[0].name = "mine"
    assert_equal(m.keys()[0].name, "first")
    assert_equal(m.values(keys[0])[1][0], 22)
    var result = m.pop(keys[0])
    var latest = result.take()
    latest[0] = 33
    assert_equal(m.pop_all(keys[0])[0][0], 11)
    assert_equal(latest[0], 33)


def test_overflow_preserves_groups() raises:
    var m = HashMultiMap[Int, Int]()
    m.insert(2, 1)
    # A full-size table is impractical. Exercise the guard before lookup.
    m._size = Int.max
    with assert_raises(contains="multimap size overflow"):
        m.insert(2, 2)
    assert_equal(m.count(2), 1)
    assert_equal(m.values(2)[0], 1)
    assert_equal(len(m), Int.max)
    m._size = 1


def test_setdefault_borrows_existing_storage() raises:
    var d = HashMap[Int, List[Int], _cluster, 16]()
    var reference = Dict[Int, List[Int]]()
    for i in range(240):
        var key = i % 43
        d.setdefault(key, [i]).append(i + 1)
        reference.setdefault(key, [i]).append(i + 1)
        assert_equal(d.borrow_value(key), reference[key])
        if i % 13 == 0:
            assert_true(d.remove(key))
            _ = reference.pop(key)
    assert_equal(len(d), len(reference))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
