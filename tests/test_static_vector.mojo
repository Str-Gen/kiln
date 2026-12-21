from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_false,
    assert_raises,
    assert_true,
)

from datastructures import StaticVector
from lifetime_probe import LifetimeProbe


def _trace[N: Int]() raises:
    var values = StaticVector[Int, N]()
    var model = List[Int]()
    var state = UInt64(20261221)
    for step in range(4000):
        state = state * 6364136223846793005 + 1442695040888963407
        var operation = Int(state >> 32) % 13
        var n = len(model)
        var x = Int(state % 1001) - 500
        var i = Int((state >> 16) % UInt64(n + 1))
        if operation < 7:
            if n == N:
                with assert_raises():
                    values.insert(i, x)
                assert_equal(values.try_append(x).or_else(999), x)
            elif operation < 3:
                values.insert(i, x)
                model.insert(i, x)
            elif operation < 5:
                assert_false(Bool(values.try_append(x)))
                model.append(x)
            else:
                values.append(x)
                model.append(x)
        elif operation < 11:
            if n == 0:
                with assert_raises():
                    _ = values.pop()
            elif i == n:
                assert_equal(values.pop(), model.pop())
            elif operation == 10:
                values[i] = step
                model[i] = step
            else:
                assert_equal(values.pop(i), model.pop(i))
        elif operation == 11:
            var other = values.copy()
            values.clear()
            values = other^
        else:
            values.clear()
            model.clear()
        assert_equal(len(values), len(model))
        assert_equal(values.capacity(), N)
        var seen = 0
        for item in values:
            assert_equal(item, model[seen])
            assert_equal(values[seen], model[seen])
            seen += 1
        assert_equal(seen, len(model))


def test_against_list() raises:
    _trace[0]()
    _trace[1]()
    _trace[3]()
    _trace[17]()


def test_shift_boundaries_and_array() raises:
    var values = StaticVector[Int, 67]()
    var fixed = Array[Int, 67](fill=0)
    for i in range(67):
        values.append(i)
        fixed[i] = i
    for i in range(67):
        assert_equal(values[i], fixed[i])
        assert_equal(values.pop(i), i)
        for j in range(len(values)):
            assert_equal(values[j], fixed[j + Int(j >= i)])
        values.insert(i, i)
    for ref item in values:
        item *= 2
    var view = values.span()
    for i in range(67):
        assert_equal(view[i], 2 * fixed[i])
    view[0] = 9
    assert_equal(values[0], 9)
    assert_equal(List(values), List(values.span()))


def test_rejection_and_copy() raises:
    var empty = StaticVector[String, 0]()
    assert_equal(len(empty.span()), 0)
    with assert_raises():
        empty.append("rejected")
    assert_equal(empty.try_append("retained").or_else(""), "retained")
    var values = StaticVector[List[String], 2]()
    values.insert(0, ["a"])
    for i in [Int.min, -1, 1, 2, Int.max]:
        with assert_raises():
            _ = values[i]
        with assert_raises():
            _ = values.pop(i)
        if i != 1:
            with assert_raises():
                values.insert(i, ["rejected"])
    values.insert(1, ["b"])
    with assert_raises():
        values.append(["full"])
    with assert_raises():
        values.insert(1, ["full"])
    var independent = values.copy()
    values[0].append("extra")
    assert_equal(independent[0], ["a"])
    var moved = values^
    assert_equal(moved.pop(), ["b"])
    assert_equal(moved.pop(), ["a", "extra"])
    moved.clear()
    moved.clear()
    moved.append(["reused"])
    assert_equal(moved[0], ["reused"])


def test_move_only_lifetime() raises:
    var destroyed = ArcPointer(List[Int](length=7, fill=0))
    var moves = ArcPointer(0)
    var values = StaticVector[LifetimeProbe, 3]()
    values.append(LifetimeProbe(0, destroyed, moves))
    values.insert(0, LifetimeProbe(1, destroyed, moves))
    values.insert(1, LifetimeProbe(2, destroyed, moves))
    var rejected = values.try_append(LifetimeProbe(3, destroyed, moves))
    assert_true(Bool(rejected))
    var recovered = rejected.take()
    assert_equal(recovered.id, 3)
    with assert_raises():
        values.append(LifetimeProbe(4, destroyed, moves))
    with assert_raises():
        values.insert(0, LifetimeProbe(5, destroyed, moves))
    with assert_raises():
        values.insert(-1, LifetimeProbe(6, destroyed, moves))
    assert_equal(destroyed[], [0, 0, 0, 0, 1, 1, 1])
    var before = moves[]
    var moved = values^
    assert_equal(moves[] - before, 3)
    var ids = List[Int]()
    for element in moved:
        ids.append(element.id)
    assert_equal(ids, [1, 2, 0])
    assert_equal(moves[] - before, 3)
    var taken = moved.pop(1)
    assert_equal(taken.id, 2)
    assert_equal(moved[1].id, 0)
    assert_false(Bool(moved.try_append(recovered^)))
    moved.clear()
    moved.clear()
    assert_equal(destroyed[], [1, 1, 0, 1, 1, 1, 1])
    moved.append(taken^)
    _ = moved^
    assert_equal(destroyed[], [1, 1, 1, 1, 1, 1, 1])


def test_shift_move_counts() raises:
    var destroyed = ArcPointer(List[Int](length=35, fill=0))
    var moves = ArcPointer(0)
    var values = StaticVector[LifetimeProbe, 18]()
    for i in range(17):
        values.append(LifetimeProbe(i, destroyed, moves))
    var fixed_moves = 0
    for shifted in range(18):
        var index = 17 - shifted
        var before = moves[]
        values.insert(index, LifetimeProbe(17 + shifted, destroyed, moves))
        var removed = values.pop(index)
        if shifted == 0:
            fixed_moves = moves[] - before
        assert_equal(moves[] - before, fixed_moves + 2 * shifted)
        assert_equal(removed.id, 17 + shifted)
    values.clear()
    for count in destroyed[]:
        assert_equal(count, 1)


@fieldwise_init
struct Empty(Copyable, Movable):
    pass


def test_element_layouts() raises:
    var empty = StaticVector[Empty, 3]()
    empty.append(Empty())
    empty.insert(0, Empty())
    _ = empty.pop(0)
    assert_equal(len(empty), 1)
    var aligned = StaticVector[SIMD[.float64, 8], 4]()
    aligned.append(SIMD[.float64, 8](5))
    aligned.insert(0, SIMD[.float64, 8](7))
    assert_equal(aligned.pop(0)[7], Float64(7))
    assert_equal(aligned[0][7], Float64(5))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
