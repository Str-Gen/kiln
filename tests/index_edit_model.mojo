"""Rebuild both views from the standard Dict and sorted tuple keys."""
from std.testing import assert_equal, assert_true
from datastructures import IndexedRecord, MultiIndex

comptime ID = Tuple[Int, Int]
comptime Fields = Tuple[Int, Int, Int]


def ident(i: Int) -> ID:
    return (i % 5, i // 5)


@fieldwise_init
struct Row(Copyable, IndexedRecord, Movable):
    comptime Primary = ID
    comptime Secondary = Fields

    var id: Int
    var group: Int
    var day: Int
    var room: Int
    var stamp: Int

    def primary_key(self) -> ID:
        return ident(self.id)

    def secondary_key(self) -> Fields:
        return (self.group, self.day, self.room)


def collide(key: ID) -> UInt64:
    return 17


def make(i: Int, t: Int) -> Row:
    return Row(i, t * 3 % 5, (t // 5) % 3, (t // 15) % 2, t)


comptime Model = Dict[ID, Tuple[Row, Int]]
comptime Rank = Tuple[Int, Int, Int, Int, Int]


def sorted_rows(model: Model) raises -> List[Rank]:
    var out = List[Rank]()
    for row in model.values():
        ref x = row[0]
        out.append((x.group, x.day, x.room, row[1], x.id))
    sort(out)
    return out^


def check[
    h: def(ID) thin -> UInt64
](store: MultiIndex[Row, h], model: Model) raises:
    assert_equal(len(store), len(model))
    var ordered = sorted_rows(model)
    var i = 0
    for row in store.ordered():
        assert_true(i < len(ordered))
        assert_equal(row.id, ordered[i][4])
        ref expected = model[row.primary_key()][0]
        assert_equal(row.stamp, expected.stamp)
        assert_equal(row.secondary_key(), expected.secondary_key())
        ref by_id = store[ident(row.id)]
        assert_equal(by_id.stamp, row.stamp)
        assert_equal(by_id.id, row.id)
        assert_equal(by_id.secondary_key(), row.secondary_key())
        i += 1
    assert_equal(i, len(model))
