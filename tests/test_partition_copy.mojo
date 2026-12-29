"""Compare stable prefixes with two independently filtered lists."""

from std.iter import filter
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal

from datastructures import partition_copy


@fieldwise_init
struct _Tag(Equatable, ImplicitlyCopyable, Writable):
    var key: Int
    var index: Int


def _check(source: List[_Tag], left: Int, right: Int) raises:
    var yes = List[_Tag]()
    var no = List[_Tag]()
    for row in filter(source, lambda x: x.key == 1):
        yes.append(row)
    for row in filter(source, lambda x: x.key == 0):
        no.append(row)
    var end = len(source)
    if left < len(yes):
        end = yes[left].index
    if right < len(no):
        end = min(end, no[right].index)
    var seen = List[Int]()

    def select(row: _Tag) {mut seen} -> Bool:
        seen.append(row.index)
        return row.key == 1

    var sentinel = _Tag(-1, -1)
    var a = List[_Tag](length=left + 2, fill=sentinel)
    var b = List[_Tag](length=right + 2, fill=sentinel)
    var counts = partition_copy(
        source, a[1 : left + 1], b[1 : right + 1], select
    )
    assert_equal(counts.consumed(), end)
    assert_equal(len(seen), min(end + 1, len(source)))
    for i in range(len(seen)):
        assert_equal(seen[i], i)
    var matched = 0
    var rejected = 0
    for i in range(end):
        if source[i].key:
            assert_equal(a[1 + matched], yes[matched])
            matched += 1
        else:
            assert_equal(b[1 + rejected], no[rejected])
            rejected += 1
    assert_equal(counts.matched, matched)
    assert_equal(counts.rejected, rejected)
    assert_equal(a[0], sentinel)
    assert_equal(b[0], sentinel)
    for i in range(1 + matched, len(a)):
        assert_equal(a[i], sentinel)
    for i in range(1 + rejected, len(b)):
        assert_equal(b[i], sentinel)

    var more_a = List[_Tag](length=len(yes) - matched, fill=sentinel)
    var more_b = List[_Tag](length=len(no) - rejected, fill=sentinel)
    var rest = partition_copy(
        source[end:], more_a, more_b, lambda x: x.key == 1
    )
    assert_equal(rest.consumed() + counts.consumed(), len(source))
    assert_equal(rest.matched, len(more_a))
    assert_equal(rest.rejected, len(more_b))
    for i in range(len(more_a)):
        assert_equal(more_a[i], yes[i + matched])
    for i in range(len(more_b)):
        assert_equal(more_b[i], no[i + rejected])


def test_exhaustive_masks_and_capacity_pairs() raises:
    for n in range(9):
        for mask in range(1 << n):
            var source = List[_Tag]()
            for i in range(n):
                source.append(_Tag((mask >> i) & 1, i))
            for left in range(n + 2):
                for right in range(n + 2):
                    _check(source, left, right)


@fieldwise_init
struct _Record(Copyable, Movable):
    var name: String
    var copies: ArcPointer[Int]
    var drops: ArcPointer[Int]

    def __init__(out self, *, copy: Self):
        self.name = copy.name.copy()
        self.copies = copy.copies
        self.drops = copy.drops
        self.copies[] += 1

    def __deinit__(deinit self):
        self.drops[] += 1


def test_replacement_and_no_speculative_copy() raises:
    var copies = ArcPointer(0)
    var drops = ArcPointer(0)
    var source: List[_Record] = [
        _Record("north", copies, drops),
        _Record("south", copies, drops),
        _Record("north", copies, drops),
    ]
    var a: List[_Record] = [_Record("left", copies, drops)]
    var b: List[_Record] = [_Record("right", copies, drops)]
    var before = drops[]
    var counts = partition_copy(source, a, b, lambda row: row.name == "north")
    assert_equal(counts.consumed(), 2)
    assert_equal(copies[], 2)
    assert_equal(drops[] - before, 2)
    a[0].name += "west"
    assert_equal(a[0].name, "northwest")
    assert_equal(source[0].name, "north")
    assert_equal(b[0].name, "south")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
