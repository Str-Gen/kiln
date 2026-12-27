from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import PermutationView, ViewError, IntSum, inclusive_scan


def test_aliases_and_snapshot() raises:
    var a: List[Int] = [4, 3, 2, 1]
    var indices: List[Int] = [3, 1, 3, 0, 3]
    var view = PermutationView(MutSpan(a), indices.copy())
    indices[2] = Int.max
    view[2] = 12
    assert_equal(view[0], 12)
    var copy = view.copy()
    copy[1] += 10
    assert_equal(view[1], 13)
    assert_equal(len(view), 5)
    var it = iter(view)
    assert_equal(it.bounds()[0], 5)
    var sums: List[Int] = [12, 25, 37, 41, 53]
    assert_equal(inclusive_scan[IntSum](it), sums)
    assert_equal(a[3], 12)
    assert_equal(a[1], 13)


def test_repeated_random_maps() raises:
    var xs = List[Int]()
    for n in range(64):
        var idx = List[Int]()
        for i in range(n * 2):
            idx.append((i * 97 + 19) % n)
        var v = PermutationView(ImmSpan(xs), idx.copy())
        var j = 0
        for x in v:
            assert_equal(v.offset(j), idx[j])
            assert_equal(x, xs[idx[j]])
            j += 1
        assert_equal(j, n * 2)
        xs.append(n * n + 17)


def test_invalid_and_empty() raises:
    var a: List[Int] = [1, 2]
    for i in [Int.min, -1, 2, Int.max]:
        var bad: List[Int] = [1, 0, i]
        with assert_raises(error=ViewError.index_out_of_bounds):
            _ = PermutationView(MutSpan(a), bad^)
    var v = PermutationView(ImmSpan(a), List[Int]())
    assert_equal(len(v), 0)
    for i in [Int.min, -1, 0, Int.max]:
        with assert_raises(error=ViewError.index_out_of_bounds):
            _ = v[i]
    assert_equal(a[1], 2)


@fieldwise_init
struct _Entry(Movable):
    var value: Int


def test_move_only_updates() raises:
    var a = List[_Entry]()
    for i in range(6):
        a.append(_Entry(i))
    var idx: List[Int] = [3, 2, 3, 3]
    var v = PermutationView(MutSpan(a), idx^)
    for ref item in v:
        item.value += 2
    assert_equal(v[2].value, 9)
    assert_equal(a[2].value, 4)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
