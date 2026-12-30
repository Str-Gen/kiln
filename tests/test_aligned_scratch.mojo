"""Borrow only live slots and destroy every initialized element exactly once."""
from std.testing import TestSuite, assert_equal, assert_raises
from std.memory import ArcPointer
from datastructures import AlignedScratch, AlignmentError
from lifetime_probe import LifetimeProbe


def _read(row: AlignedScratch[Int, 256], i: Int) -> Int:
    return row.span()[i]


def test_model() raises:
    for capacity in [0, 1, 7, 65]:
        var row = AlignedScratch[Int, 256](capacity)
        var model = List[Int]()
        assert_equal(row.capacity(), capacity)
        var x = UInt64(20261230)
        for step in range(4096):
            x = x * 6364136223846793005 + 1442695040888963407
            var op = Int(x >> 33) % 5
            if op == 0:
                row.clear()
                model.clear()
            elif op == 1:
                var keep = Int(x >> 19) % (len(model) + 1)
                row.truncate(keep)
                while len(model) > keep:
                    _ = model.pop()
            elif op == 2 and len(model):
                row.span()[0] = step
                model[0] = step
            elif op == 3:
                var count = Int(x >> 10) % (capacity - len(model) + 1)
                row.extend(count, init_with=lambda i: i * i)
                for _ in range(count):
                    model.append(len(model) * len(model))
            elif len(model) < capacity:
                row.append(step)
                model.append(step)
            else:
                with assert_raises(error=AlignmentError.no_space):
                    row.append(step)
            assert_equal(len(row), len(model))
            assert_equal(row.remaining(), capacity - len(model))
            assert_equal(len(row.span()), len(model))
            if len(row):
                assert_equal(Int(row.span().unsafe_ptr()) % 256, 0)
            for i in range(len(model)):
                assert_equal(_read(row, i), model[i])


def test_prefix_rollback() raises:
    for stop in range(2, 10):
        var drops = ArcPointer(List[Int](length=10, fill=0))
        var moves = ArcPointer(0)
        var calls = List[Int]()
        var row = AlignedScratch[LifetimeProbe, 128](9)
        for i in range(2):
            row.append(LifetimeProbe(i, drops, moves))
        var address = Int(row.span().unsafe_ptr())
        assert_equal(address % 128, 0)

        def make(
            i: Int,
        ) raises {stop, drops, moves, mut calls} -> LifetimeProbe:
            calls.append(i)
            if i == stop:
                raise Error("stop")
            return LifetimeProbe(i, drops, moves)

        if stop < 9:
            with assert_raises(contains="stop"):
                row.extend(7, init_with=make)
            assert_equal(len(row), 2)
            assert_equal(len(calls), stop - 1)
        else:
            row.extend(7, init_with=make)
            assert_equal(len(row), 9)
            with assert_raises(error=AlignmentError.no_space):
                row.append(LifetimeProbe(9, drops, moves))
            assert_equal(drops[][9], 1)
            row.truncate(2)
        for i in range(9):
            assert_equal(drops[][i], Int(i >= 2 and i < stop))
        var moved = row^
        assert_equal(Int(moved.span().unsafe_ptr()), address)
        assert_equal(moved.span()[1].id, 1)
        moved.truncate(1)
        assert_equal(drops[][1], 1)
        _ = moved^
        assert_equal(drops[][0], 1)


def test_checked_requests() raises:
    var calls = 0

    def make(i: Int) raises {mut calls} -> Int:
        calls += 1
        return i

    with assert_raises(error=AlignmentError.negative):
        _ = AlignedScratch[Int](-1)
    with assert_raises(error=AlignmentError.overflow):
        _ = AlignedScratch[Int](Int.max)
    var row = AlignedScratch[Int](2)
    row.append(0)
    with assert_raises(contains="negative"):
        row.extend(-1, init_with=make)
    with assert_raises(contains="no_space"):
        row.extend(Int.max, init_with=make)
    for n in [-1, 2, Int.max]:
        with assert_raises(error=AlignmentError.invalid_mark):
            row.truncate(n)
    row.extend(0, init_with=make)
    assert_equal(calls, 0)
    assert_equal(len(row), 1)


@fieldwise_init
struct Ticket(Movable):
    var id: Int
    var log: ArcPointer[List[Int]]

    def __deinit__(deinit self):
        self.log[].append(self.id)


def test_drop_order() raises:
    var log = ArcPointer(List[Int]())
    var row = AlignedScratch[Ticket, 1](7)
    for i in range(6):
        row.append(Ticket(i, log.copy()))
    row.truncate(3)
    assert_equal(log[], [3, 4, 5])
    row.append(Ticket(6, log.copy()))
    row.clear()
    row.clear()
    assert_equal(log[], [3, 4, 5, 0, 1, 2, 6])
    row.append(Ticket(7, log.copy()))
    _ = row^
    assert_equal(log[], [3, 4, 5, 0, 1, 2, 6, 7])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
