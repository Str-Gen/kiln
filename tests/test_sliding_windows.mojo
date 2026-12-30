"""Check indexed and streamed windows against pinned span slicing."""
from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import sliding_windows, ViewError


def test_all_widths_and_steps() raises:
    var items = List[Int]()
    for i in range(40):
        items.append(37 * i - 9)
    for n in range(33):
        var data = ImmSpan(items)[1 : n + 1]
        for width in range(1, 36):
            for step in [1, 2, 3, 7, 17, 34]:
                var view = sliding_windows(data, width, step=step)
                var it = view.__iter__()
                var count = 0
                for first in range(0, n, step):
                    if width > n - first:
                        break
                    var want = data[first : first + width]
                    assert_equal(it.bounds()[0], len(view) - count)
                    var part = next(it)
                    assert_equal(part, want)
                    assert_equal(view[count], want)
                    assert_true(part.unsafe_ptr() == want.unsafe_ptr())
                    count += 1
                assert_equal(len(view), count)
                assert_equal(it.bounds()[1].value(), 0)
                for _ in range(2):
                    with assert_raises():
                        _ = next(it)


def test_checks_and_large_step() raises:
    var data: List[String] = ["A", "B", "C"]
    var s = ImmSpan(data)
    for bad in [Int.min, -1, 0]:
        with assert_raises(error=ViewError.invalid_width):
            _ = sliding_windows(s[:0], bad, step=bad)
        with assert_raises(error=ViewError.invalid_step):
            _ = sliding_windows(s, 1, step=bad)
    assert_equal(len(sliding_windows(s, Int.max)), 0)
    var one = sliding_windows(s, 2, step=Int.max)
    assert_equal(len(one), 1)
    assert_equal(one[0], s[:2])
    for i in [Int.min, -1, 1, Int.max]:
        with assert_raises(error=ViewError.index_out_of_bounds):
            _ = one[i]


@fieldwise_init
struct Item(Movable):
    var id: Int


def test_borrow_move_only() raises:
    var values = List[Item]()
    for i in range(9):
        values.append(Item(i))
    var data = ImmSpan(values)
    var view = sliding_windows(data, 3)
    var saved = view[2]
    var copy = view.copy()
    var i = 0
    for part in view^:
        assert_equal(part[1].id, i + 1)
        assert_true(Pointer(to=part[2]) == Pointer(to=data[i + 2]))
        i += 1
    assert_equal(i, 7)
    assert_true(Pointer(to=saved[0]) == Pointer(to=copy[1][1]))
    assert_equal(saved[2].id, 4)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
