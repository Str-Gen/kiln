"""Flat and nested list traversal agree, including empty and aliased cells."""
from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import flatten, sliding_windows, chunks, ViewError


def test_all_ragged_lengths() raises:
    for code in range(1024):
        var rows = List[List[Int]]()
        var expected = List[Int]()
        for r in range(5):
            var items = List[Int]()
            for i in range((code >> (2 * r)) & 3):
                items.append(17 * r + i)
            expected.extend(Span(items))
            rows.append(items^)
        var view = flatten(ImmSpan(rows))
        assert_equal(view.count(), len(expected))
        var it = view.__iter__()
        for i in range(len(expected)):
            assert_equal(next(it), expected[i])
            assert_equal(view[i], expected[i])
        for _ in range(2):
            with assert_raises():
                _ = next(it)
            assert_equal(it.bounds()[1].value(), 0)
        for pos in [-1, len(expected), Int.max]:
            with assert_raises(error=ViewError.index_out_of_bounds):
                _ = view[pos]
        assert_equal(List(view), expected)


def test_empty_runs() raises:
    var rows = List[List[String]]()
    var empty = flatten(ImmSpan(rows))
    assert_equal(empty.count(), 0)
    for _ in range(4096):
        rows.append(List[String]())
    rows.append([String("one")])
    for _ in range(4096):
        rows.append(List[String]())
    var view = flatten(MutSpan(rows))
    var alias = view.copy()
    view[0] = String("new")
    assert_equal(alias[0], "new")
    for ref cell in view:
        cell += "!"
    assert_equal(rows[4096][0], "new!")


@fieldwise_init
struct Cell(Movable):
    var n: Int


def test_move_only_references() raises:
    var rows = List[List[Cell]]()
    for i in range(7):
        var items = List[Cell]()
        for j in range(i):
            items.append(Cell(10 * i + j))
        rows.append(items^)
    var flat = flatten(MutSpan(rows))
    var n = 0
    for ref x in flat:
        x.n += n
        n += 1
    assert_equal(n, 21)
    assert_equal(flat[20].n, 85)
    assert_true(Pointer(to=flat[0]) == Pointer(to=rows[1][0]))


def test_move_only_groups() raises:
    var items = List[Cell]()
    for i in range(13):
        items.append(Cell(i))
    var cells = flatten(chunks(MutSpan(items), 5))
    cells[5].n = -1
    for ref cell in cells:
        cell.n += 1
    for i in range(13):
        assert_equal(items[i].n, 0 if i == 5 else i + 1)
    var visits = 0
    for ref cell in flatten(sliding_windows(ImmSpan(items), 3)):
        assert_equal(cell.n, items[visits // 3 + visits % 3].n)
        visits += 1
    assert_equal(visits, 33)


def test_cursor_copies() raises:
    var data: List[List[Int]] = [[], [3], [], [4, 5], []]
    var flat = flatten(ImmSpan(data))
    var a = flat.__iter__()
    assert_equal(next(a), 3)
    var b = a.copy()
    assert_equal(next(a), 4)
    assert_equal(next(a), 5)
    assert_equal(next(b), 4)
    assert_equal(next(b), 5)


def test_composed_groups() raises:
    var data: List[Int] = [2, 3, 5, 7, 11, 13, 17]
    for width in range(1, 10):
        var parts = chunks(ImmSpan(data), width)
        var v = flatten(parts)
        assert_equal(v.count(), len(data))
        assert_equal(List(v), data)
        var prefix = flatten(chunks[True](ImmSpan(data), width))
        assert_equal(prefix.count(), len(data) // width * width)
        var visits = flatten(sliding_windows(ImmSpan(data), width))
        var want = List[Int]()
        for i in range(len(data) - width + 1):
            want.extend(ImmSpan(data)[i : i + width])
        assert_equal(List(visits), want)
    var same = flatten(sliding_windows(ImmSpan(data), 3))
    assert_true(Pointer(to=same[2]) == Pointer(to=same[6]))
    for ref x in flatten(chunks(MutSpan(data), 3)):
        x += 2
    assert_equal(data, [4, 5, 7, 9, 13, 15, 19])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
