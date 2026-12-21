"""Cross-check point and interval results after each state transition."""

from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_false,
    assert_raises,
    assert_true,
)
from datastructures import IndexedRecord, MultiIndex
from lifetime_probe import LifetimeProbe


@fieldwise_init
struct Job(IndexedRecord, Movable):
    comptime Primary = Int
    comptime Secondary = Int
    var id: Int
    var priority: Int
    var stamp: Int

    def primary_key(self) -> Int:
        return self.id

    def secondary_key(self) -> Int:
        return self.priority


@fieldwise_init
struct Expected(Comparable, Copyable, Movable):
    var id: Int
    var priority: Int
    var stamp: Int
    var ticket: Int

    def __lt__(self, other: Self) -> Bool:
        if self.priority != other.priority:
            return self.priority < other.priority
        return self.ticket < other.ticket

    def __eq__(self, other: Self) -> Bool:
        return self.priority == other.priority and self.ticket == other.ticket


def collide(id: Int) -> UInt64:
    return 3


def check[
    h: def(Int) thin -> UInt64
](
    jobs: MultiIndex[Job, h], model: Dict[Int, Expected], lo: Int, hi: Int
) raises:
    assert_equal(len(jobs), len(model))
    var ordered = List[Expected]()
    for row in model.values():
        assert_true(row.id in jobs)
        ref job = jobs[row.id]
        assert_equal(job.id, row.id)
        assert_equal(job.priority, row.priority)
        assert_equal(job.stamp, row.stamp)
        ordered.append(row.copy())
    sort(ordered)
    var pos = 0
    for job in jobs.range(-20, 20):
        assert_true(pos < len(ordered))
        assert_equal(job.id, ordered[pos].id)
        assert_equal(job.stamp, ordered[pos].stamp)
        pos += 1
    assert_equal(pos, len(ordered))
    var expected = List[Int]()
    for row in ordered:
        if lo <= row.priority and row.priority < hi:
            expected.append(row.id)
    var actual = List[Int]()
    for job in jobs.range(lo, hi):
        actual.append(job.id)
    assert_equal(actual, expected)


def exercise[h: def(Int) thin -> UInt64]() raises:
    var jobs = MultiIndex[Job, h]()
    var model = Dict[Int, Expected]()
    check[h](jobs, model, 1, 0)
    with assert_raises():
        _ = jobs[0].id
    assert_false(jobs.erase(2))
    assert_false(jobs.replace(2, Job(3, 0, 0)))
    var state = 7581
    for step in range(2600):
        state = (state * 48271) % 2147483647
        var old = state % 127
        var new = (state // 127) % 127
        var p = (state // 65536) % 17 - 8
        var op = state % 5
        if step < 160:
            op = 0
            new = step % 127
        elif step >= 2400:
            op = 4
            old = step % 127
        if op < 2:
            var ok = new not in model
            assert_equal(jobs.insert(Job(new, p, step)), ok)
            if ok:
                model[new] = Expected(new, p, step, step)
        elif op < 4:
            if op == 3:
                new = old
            var ok = old in model and (old == new or new not in model)
            assert_equal(jobs.replace(old, Job(new, p, step)), ok)
            if ok:
                var prior = model.pop(old)
                model[new] = Expected(new, p, step, prior.ticket)
        else:
            assert_equal(jobs.erase(old), old in model)
            if old in model:
                _ = model.pop(old)
        assert_equal(old in jobs, old in model)
        assert_equal(new in jobs, new in model)
        check[h](jobs, model, old % 23 - 11, new % 23 - 11)
    assert_equal(len(jobs), 0)
    assert_true(jobs._rows.capacity() <= 4)
    assert_true(jobs._primary.capacity() <= 8)
    assert_true(jobs.insert(Job(1, 7, 42)))
    assert_equal(jobs[1].stamp, 42)


def test_dict_and_sorted_list_after_each_operation() raises:
    exercise[MultiIndex[Job].hash_key]()
    exercise[collide]()


@fieldwise_init
struct Named(IndexedRecord, Movable):
    comptime Primary = String
    comptime Secondary = String
    var name: String
    var category: String

    def primary_key(self) -> String:
        return self.name.copy()

    def secondary_key(self) -> String:
        return self.category.copy()


def test_owned_keys_rollback_and_ticket_order() raises:
    var jobs = MultiIndex[Named]()
    assert_true(jobs.insert(Named("a", "y")))
    assert_true(jobs.insert(Named("b", "x")))
    assert_true(jobs.insert(Named("c", "x")))
    assert_false(jobs.replace("a", Named("c", "x")))
    assert_false(jobs.replace("absent", Named("d", "x")))
    assert_equal(jobs["a"].category, "y")
    assert_true(jobs.replace("a", Named("d", "x")))
    assert_false("a" in jobs)
    assert_true(jobs.erase("b"))
    assert_true(jobs.insert(Named("b", "x")))
    var moved = jobs^
    var names = List[String]()
    for row in moved.range("x", "y"):
        names.append(row.name.copy())
    assert_equal(names, ["d", "c", "b"])
    assert_equal(moved["c"].category, "x")


@fieldwise_init
struct TrackedJob(IndexedRecord, Movable):
    comptime Primary = Int
    comptime Secondary = Int
    var key: Int
    var payload: LifetimeProbe

    def primary_key(self) -> Int:
        return self.key

    def secondary_key(self) -> Int:
        return self.payload.id % 3


def test_move_only_payload_lifetimes() raises:
    var drops = ArcPointer(List[Int](length=70, fill=0))
    var moves = ArcPointer(0)
    var jobs = MultiIndex[TrackedJob, collide]()
    for i in range(65):
        assert_true(jobs.insert(TrackedJob(i, LifetimeProbe(i, drops, moves))))
    assert_equal(drops[], List[Int](length=70, fill=0))
    assert_false(jobs.insert(TrackedJob(5, LifetimeProbe(65, drops, moves))))
    assert_false(
        jobs.replace(1, TrackedJob(5, LifetimeProbe(66, drops, moves)))
    )
    assert_false(
        jobs.replace(99, TrackedJob(7, LifetimeProbe(67, drops, moves)))
    )
    assert_true(
        jobs.replace(5, TrackedJob(75, LifetimeProbe(68, drops, moves)))
    )
    assert_true(jobs.erase(0))
    assert_true(jobs.insert(TrackedJob(0, LifetimeProbe(69, drops, moves))))
    var before = moves[]
    var seen = 0
    for row in jobs.range(0, 3):
        assert_equal(jobs[row.key].payload.id, row.payload.id)
        seen += 1
    assert_equal(moves[], before)
    assert_equal(seen, 65)
    for i in range(70):
        assert_equal(drops[][i], Int(i == 0 or i == 5 or (65 <= i and i < 68)))
    _ = jobs^
    assert_equal(drops[], List[Int](length=70, fill=1))


@fieldwise_init
struct Priority(Comparable, Copyable, Movable):
    var value: Int
    var comparisons: ArcPointer[Int]
    var copies: ArcPointer[Int]

    def __init__(out self, *, copy: Self):
        self.value = copy.value
        self.comparisons = copy.comparisons
        self.copies = copy.copies
        self.copies[] += 1

    def __lt__(self, other: Self) -> Bool:
        self.comparisons[] += 1
        return self.value < other.value

    def __eq__(self, other: Self) -> Bool:
        return self.value == other.value


@fieldwise_init
struct Counted(IndexedRecord, Movable):
    comptime Primary = Int
    comptime Secondary = Priority
    var key: Int
    var comparisons: ArcPointer[Int]
    var copies: ArcPointer[Int]

    def primary_key(self) -> Int:
        return self.key

    def secondary_key(self) -> Priority:
        return Priority(self.key // 4, self.comparisons, self.copies)


def test_range_uses_successors() raises:
    var comparisons = ArcPointer(0)
    var copies = ArcPointer(0)
    var jobs = MultiIndex[Counted]()
    for i in range(4096):
        assert_true(jobs.insert(Counted(i, comparisons, copies)))
    comparisons[] = 0
    copies[] = 0
    var k = 0
    for row in jobs.range(
        Priority(1, comparisons, copies), Priority(1023, comparisons, copies)
    ):
        assert_equal(row.key, k + 4)
        k += 1
    assert_equal(k, 4088)
    assert_equal(copies[], 0)
    # One bounds check and two descents of at most 2 log2(n+1) levels.
    assert_true(comparisons[] <= 51)


def test_ticket_exhaustion_preserves_both_indexes() raises:
    var jobs = MultiIndex[Job]()
    assert_true(jobs.insert(Job(1, 2, 1)))
    jobs._next = ~UInt64(0) - 1
    assert_true(jobs.insert(Job(2, 2, 2)))
    assert_false(jobs.insert(Job(1, 7, 3)))
    with assert_raises():
        _ = jobs.insert(Job(3, 2, 3))
    assert_false(3 in jobs)
    assert_true(jobs.replace(2, Job(4, 2, 4)))
    assert_equal(jobs[1].stamp, 1)
    assert_equal(jobs[4].stamp, 4)
    var ids = List[Int]()
    for row in jobs.range(2, 3):
        ids.append(row.id)
    assert_equal(ids, [1, 4])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
