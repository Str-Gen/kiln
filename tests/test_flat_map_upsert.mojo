from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import FlatMap, MapEntry


def test_sequential_model() raises:
    var m = FlatMap[Int, Int]()
    var d = Dict[Int, Int]()
    var s = UInt64(1001)
    for batch in range(512):
        var rows = List[MapEntry[Int, Int]]()
        var before = len(d)
        var key = -50
        for i in range(batch % 67):
            s = s * 6364136223846793005 + 1442695040888963407
            key += Int((s >> 32) % 4)
            var val = batch * 100 + i
            rows.append(MapEntry[Int, Int](key, val))
            d[key] = val
        assert_equal(m.upsert_sorted(rows^), len(d) - before)
        var keys = List[Int]()
        for k in d.keys():
            keys.append(k)
        sort(keys)
        var got = m.entries_view()
        assert_equal(len(got), len(keys))
        for i in range(len(keys)):
            assert_equal(got[i].key, keys[i])
            assert_equal(got[i].value, d[keys[i]])


def test_late_rejection() raises:
    comptime Row = MapEntry[Int, String]
    var m = FlatMap[Int, String]()
    _ = m.insert_or_assign(1, "untouched")
    var bad: List[Row] = [
        Row(0, "new"),
        Row(1, "replace"),
        Row(3, "late"),
        Row(2, "oops"),
    ]
    with assert_raises():
        _ = m.upsert_sorted(bad^)
    assert_equal(len(m), 1)
    assert_equal(m[1], "untouched")
    assert_equal(m.upsert_sorted([]), 0)
    var extremes: List[Row] = [Row(Int.min, "lo"), Row(Int.max, "hi")]
    assert_equal(m.upsert_sorted(extremes^), 2)
    assert_equal(m[Int.min], "lo")
    assert_equal(m[Int.max], "hi")


@fieldwise_init
struct _Tag(Comparable, Copyable, Movable):
    var rank: Int
    var stamp: Int
    var comparisons: ArcPointer[Int]
    var copies: ArcPointer[Int]

    def __init__(out self, *, copy: Self):
        self.rank = copy.rank
        self.stamp = copy.stamp
        self.comparisons = copy.comparisons
        self.copies = copy.copies
        self.copies[] += 1

    def __lt__(self, other: Self) -> Bool:
        self.comparisons[] += 1
        return self.rank < other.rank

    def __eq__(self, other: Self) -> Bool:
        return self.rank == other.rank and self.stamp == other.stamp


def test_first_key_last_value_no_copies() raises:
    var calls = ArcPointer(0)
    var copies = ArcPointer(0)
    var m = FlatMap[_Tag, _Tag]()
    var changes = List[MapEntry[_Tag, _Tag]]()
    for i in range(2048):
        if i % 2 == 0:
            _ = m.insert_or_assign(
                _Tag(i, -1, calls, copies), _Tag(i, -2, calls, copies)
            )
        for j in range(4):
            changes.append(
                MapEntry[_Tag, _Tag](
                    _Tag(i, j, calls, copies), _Tag(i, 100 + j, calls, copies)
                )
            )
    calls[] = 0
    copies[] = 0
    assert_equal(m.upsert_sorted(changes^), 1024)
    assert_equal(copies[], 0)
    assert_true(calls[] <= 6 * (8192 + 1024))
    assert_equal(m._entries.capacity(), 2048)
    var rows = m.entries_view()
    for i in range(2048):
        assert_equal(rows[i].key.rank, i)
        assert_equal(rows[i].key.stamp, -1 if i % 2 == 0 else 0)
        assert_equal(rows[i].value.stamp, 103)


@fieldwise_init
struct _Unit(Comparable, Copyable, Movable):
    def __lt__(self, other: Self) -> Bool:
        return False

    def __eq__(self, other: Self) -> Bool:
        return True


def test_zero_size_entries() raises:
    comptime Row = MapEntry[_Unit, _Unit]
    var m = FlatMap[_Unit, _Unit]()
    var rows: List[Row] = [Row(_Unit(), _Unit()), Row(_Unit(), _Unit())]
    assert_equal(m.upsert_sorted(rows^), 1)
    assert_equal(m.upsert_sorted([Row(_Unit(), _Unit())]), 0)
    assert_equal(len(m), 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
