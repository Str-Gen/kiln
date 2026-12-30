"""All tuple lengths, composite ties, extreme suffixes and comparison counts."""
from std.testing import TestSuite, assert_true, assert_equal
from std.memory import ArcPointer
from datastructures import IndexedRecord, MultiIndex
from index_edit_model import Row, Model, make, ident, sorted_rows


def test_every_prefix() raises:
    var store = MultiIndex[Row]()
    var model = Model()
    for _ in store.prefix(Tuple[]()):
        assert_true(False)
    for i in range(421):
        var x = make(i, i * 17 % 631)
        _ = store.insert(x.copy())
        model[ident(i)] = (x^, i)
    for i in range(0, 421, 5):
        _ = store.erase(ident(i))
        _ = model.pop(ident(i))
    var ordered = sorted_rows(model)
    var pos = 0
    for row in store.prefix(Tuple[]()):
        assert_equal(row.id, ordered[pos][4])
        pos += 1
    assert_equal(pos, len(model))
    for a in range(-1, 6):
        var first = List[Int]()
        for row in store.prefix((a,)):
            first.append(row.id)
        var expect = List[Int]()
        for k in ordered:
            if k[0] == a:
                expect.append(k[4])
        assert_equal(first, expect)
        for b in range(-1, 4):
            var second = List[Int]()
            for row in store.prefix((a, b)):
                second.append(row.id)
            expect.clear()
            for k in ordered:
                if k[0] == a and k[1] == b:
                    expect.append(k[4])
            assert_equal(second, expect)
            for c in range(-1, 3):
                var third = List[Int]()
                for row in store.prefix((a, b, c)):
                    third.append(row.id)
                expect.clear()
                for row in store.equal_range((a, b, c)):
                    expect.append(row.id)
                assert_equal(third, expect)


@fieldwise_init
struct Field(Comparable, Copyable, Movable):
    var rank: Int
    var copies: ArcPointer[Int]
    var calls: ArcPointer[Int]

    def __init__(out self, *, copy: Self):
        self.rank = copy.rank
        self.copies = copy.copies
        self.calls = copy.calls
        self.copies[] += 1

    def __lt__(self, other: Self) -> Bool:
        self.calls[] += 1
        return self.rank < other.rank

    def __eq__(self, other: Self) -> Bool:
        return self.rank == other.rank


@fieldwise_init
struct Item(IndexedRecord, Movable):
    comptime Primary = Int
    comptime Secondary = Tuple[String, Field, Int]
    var id: Int
    var calls: ArcPointer[Int]
    var copies: ArcPointer[Int]

    def primary_key(self) -> Int:
        return self.id

    def secondary_key(self) -> Self.Secondary:
        var suffix = Int.min if self.id % 2 else Int.max
        return (
            String("team"),
            Field(self.id % 8, self.copies, self.calls),
            suffix,
        )


def test_logarithmic_heterogeneous_lookup() raises:
    var copies = ArcPointer(0)
    var calls = ArcPointer(0)
    var store = MultiIndex[Item]()
    for i in range(2048):
        _ = store.insert(Item(i, calls, copies))
    var query = (String("team"), Field(4, copies, calls))
    calls[] = 0
    copies[] = 0
    var count = 0
    for row in store.prefix(query):
        assert_equal(row.id, 4 + 8 * count)
        count += 1
    assert_equal(count, 256)
    assert_equal(copies[], 0)
    assert_true(calls[] < 100)
    calls[] = 0
    count = 0
    for row in store.prefix((String("team"),)):
        assert_true(row.id >= 0)
        count += 1
    assert_equal(count, 2048)
    assert_equal(calls[], 0)
    assert_equal(copies[], 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
