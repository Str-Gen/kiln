"""Compare the ordered view and exact secondary ties with rebuilt lists."""
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import MultiIndex, IndexedRecord
from index_edit_model import (
    Row,
    ID,
    Fields,
    Model,
    ident,
    make,
    collide,
    check,
    sorted_rows,
)


def _verify[
    h: def(ID) thin -> UInt64
](store: MultiIndex[Row, h], model: Model) raises:
    check(store, model)
    var ordered = sorted_rows(model)
    for a in range(-1, 6):
        for b in range(3):
            for c in range(2):
                var probe: Fields = (a, b, c)
                var expected = List[Int]()
                for k in ordered:
                    if k[0] == a and k[1] == b and k[2] == c:
                        expected.append(k[4])
                var seen = List[Int]()
                var group = store.equal_range(probe)
                for row in group:
                    seen.append(row.id)
                assert_equal(seen, expected)
                var i = 0
                for row in group.copy():
                    assert_equal(row.id, expected[i])
                    i += 1
                assert_equal(i, len(expected))


def _updates[h: def(ID) thin -> UInt64](mut store: MultiIndex[Row, h]) raises:
    var model = Model()
    var ticket = 0
    _verify(store, model)
    for t in range(540):
        var i = (t * 19 + t // 11) % 113
        var item = make(i, t)
        var key = ident(i)
        if t % 5 == 1:
            var ok = key in model
            assert_equal(store.erase(key), ok)
            if ok:
                _ = model.pop(key)
        elif t % 5 == 3:
            var ok = key in model
            assert_equal(store.replace(key, item.copy()), ok)
            if ok:
                var old = model[key][1]
                model[key] = (item^, old)
        else:
            assert_equal(store.insert(item.copy()), key not in model)
            if key not in model:
                model[key] = (item^, ticket)
                ticket += 1
        check(store, model)
        if t % 31 == 0:
            _verify(store, model)
    _verify(store, model)


def test_composite_order() raises:
    var a = MultiIndex[Row]()
    var b = MultiIndex[Row, collide]()
    _updates(a)
    _updates(b)


@fieldwise_init
struct Bucket(Comparable, Copyable, Movable):
    var value: Int

    def __lt__(self, other: Self) -> Bool:
        return self.value // 10 < other.value // 10

    def __eq__(self, other: Self) -> Bool:
        return self.value == other.value


@fieldwise_init
struct Item(IndexedRecord, Movable):
    comptime Primary = Int
    comptime Secondary = Bucket
    var i: Int

    def primary_key(self) -> Int:
        return self.i

    def secondary_key(self) -> Bucket:
        return Bucket(self.i)


def test_order_equivalence_not_equality() raises:
    var store = MultiIndex[Item]()
    for i in [3, 20, 19, 10, 11, 0, 21, 17]:
        assert_true(store.insert(Item(i)))
    var ids = List[Int]()
    for row in store.equal_range(Bucket(14)):
        ids.append(row.i)
    assert_equal(ids, [19, 10, 11, 17])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
