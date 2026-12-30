"""Independent finite-domain model and ownership/invariant checks."""
from std.testing import assert_equal, assert_true, assert_raises, TestSuite
from datastructures import IndexedPriorityQueue, PriorityEntry
from std.sys import size_of


def audit(
    mut q: IndexedPriorityQueue[Int], present: List[Bool], values: List[Int]
) raises:
    q.validate()
    var count = 0
    var best = -1
    for id in range(len(present)):
        assert_equal(q.contains(id), present[id])
        if present[id]:
            count += 1
            assert_equal(q.priority_of(id), values[id])
            if best == -1 or values[id] < values[best]:
                best = id
    assert_equal(len(q), count)
    assert_true(q._heap.capacity() <= max(1, 4 * len(q)))
    if best != -1:
        var entry = q.peek_min()
        assert_equal(entry.id, best)
        assert_equal(entry.priority, values[best])
    else:
        with assert_raises():
            _ = q.peek_min()
        with assert_raises():
            _ = q.pop_min()


def test_mixed() raises:
    for u in [0, 1, 2, 3, 7, 8, 9, 31, 32, 33, 65]:
        var q = IndexedPriorityQueue[Int](u)
        var present = List[Bool](length=u, fill=False)
        var values = List[Int](length=u, fill=0)
        var state = UInt64(20260930)
        for step in range(2000):
            state = state * 6364136223846793005 + 1442695040888963407
            if u:
                var id = Int((state >> 32) % UInt64(u))
                var value = Int((state >> 16) % 31) - 15
                var op = Int(state % 7)
                if op < 2:
                    if not present[id]:
                        q.insert(id, value)
                        present[id] = True
                        values[id] = value
                    else:
                        with assert_raises():
                            q.insert(id, value)
                elif op < 4:
                    if present[id]:
                        q.change_priority(id, value)
                        values[id] = value
                    else:
                        with assert_raises():
                            q.change_priority(id, value)
                elif op == 4:
                    if present[id]:
                        var result = q.remove(id)
                        assert_equal(result.id, id)
                        assert_equal(result.priority, values[id])
                        present[id] = False
                    else:
                        with assert_raises():
                            _ = q.remove(id)
                elif op == 5 and len(q):
                    var best = -1
                    for j in range(u):
                        if present[j] and (
                            best == -1 or values[j] < values[best]
                        ):
                            best = j
                    var result = q.pop_min()
                    assert_equal(result.id, best)
                    assert_equal(result.priority, values[best])
                    present[best] = False
                if step % 113 == 0:
                    var copied = q.copy()
                    copied.clear()
                    copied.validate()
                    audit(q, present, values)
                if step % 257 == 0:
                    q.clear()
                    present = List[Bool](length=u, fill=False)
            audit(q, present, values)


def test_bulk_boundaries_and_removal() raises:
    for n in [0, 1, 2, 3, 4, 7, 8, 9, 15, 16, 17, 31, 32, 33, 64, 65, 129]:
        var entries = List[PriorityEntry[Int]]()
        var present = List[Bool](length=n, fill=True)
        var values = List[Int](length=n, fill=0)
        for id in range(n - 1, -1, -1):
            entries.append(PriorityEntry[Int](id, id % 5))
            values[id] = id % 5
        var q = IndexedPriorityQueue[Int](n, entries)
        entries.clear()
        audit(q, present, values)
        # Explicit root, interior, and last-position removals, including shrink.
        while len(q):
            var pos = len(q) // 2
            if len(q) % 3 == 0:
                pos = 0
            elif len(q) % 3 == 1:
                pos = len(q) - 1
            var id = q._heap[pos].id
            _ = q.remove(id)
            present[id] = False
            audit(q, present, values)
        # Full growth through every capacity boundary and ID reuse.
        for id in range(n):
            q.insert(id, -id)
            present[id] = True
            values[id] = -id
            audit(q, present, values)
        var copied = q.copy()
        q.clear()
        audit(copied, present, values)
        copied.validate()


def test_invalid() raises:
    with assert_raises():
        _ = IndexedPriorityQueue[Int](-1)
    comptime MAX_INT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
    with assert_raises():
        _ = IndexedPriorityQueue[Int](MAX_INT)
    var q = IndexedPriorityQueue[Int](3)
    q.insert(1, 7)
    for id in [-1, 3, MAX_INT]:
        with assert_raises():
            _ = q.contains(id)
        with assert_raises():
            _ = q.priority_of(id)
        with assert_raises():
            q.insert(id, 9)
        with assert_raises():
            q.change_priority(id, 9)
        with assert_raises():
            _ = q.remove(id)
        q.validate()
        assert_equal(len(q), 1)
        assert_equal(q.priority_of(1), 7)
    with assert_raises():
        _ = q.priority_of(0)
    for bad in [-1, 1, 3]:
        var entries: List[PriorityEntry[Int]] = [
            PriorityEntry[Int](1, 5),
            PriorityEntry[Int](bad, 6),
        ]
        with assert_raises():
            _ = IndexedPriorityQueue[Int](3, entries)
        assert_equal(entries[0].priority, 5)
    var too_many: List[PriorityEntry[Int]] = [PriorityEntry[Int](0, 1)]
    with assert_raises():
        _ = IndexedPriorityQueue[Int](0, too_many)


@fieldwise_init
struct Owned(Comparable, Copyable, Movable):
    var rank: Int
    var payload: List[String]

    def __lt__(self, other: Self) -> Bool:
        return self.rank // 3 > other.rank // 3

    def __eq__(self, other: Self) -> Bool:
        return self.rank == other.rank


def owned(rank: Int) -> Owned:
    var payload: List[String] = [
        "long owned priority payload that exceeds inline string storage"
    ]
    return Owned(rank, payload^)


def test_owned_and_equivalent_priorities() raises:
    var q = IndexedPriorityQueue[Owned](70)
    for id in range(69, -1, -1):
        var value = owned(id % 3)
        q.insert(id, value)
        value.payload.clear()
        q.validate()
    var snapshot = q.copy()
    var returned = q.priority_of(0)
    returned.payload.clear()
    var minimum = q.peek_min()
    minimum.priority.payload.clear()
    assert_equal(len(q.priority_of(0).payload), 1)
    q.change_priority(69, owned(12))
    q.validate()
    assert_equal(q.peek_min().id, 69)
    q.change_priority(69, owned(-12))
    q.validate()
    assert_equal(q.peek_min().id, 0)
    q.clear()
    for id in range(70):
        var result = snapshot.pop_min()
        assert_equal(result.id, id)
        assert_equal(len(result.priority.payload), 1)
        snapshot.validate()
    var entries: List[PriorityEntry[Owned]] = [
        PriorityEntry[Owned](2, owned(4)),
        PriorityEntry[Owned](1, owned(5)),
    ]
    var bulk = IndexedPriorityQueue[Owned](3, entries)
    entries[0].priority.payload.clear()
    bulk.validate()
    assert_equal(bulk.pop_min().id, 1)
    assert_equal(len(bulk.pop_min().priority.payload), 1)


def test_borrowed_entries_and_priorities() raises:
    var entries: List[PriorityEntry[String]] = [
        PriorityEntry[String](0, "skip"),
        PriorityEntry[String](1, "z"),
        PriorityEntry[String](2, "b"),
        PriorityEntry[String](0, "skip"),
    ]
    var queue = IndexedPriorityQueue[String](3, entries[1:3])
    entries[2].priority = "changed"
    ref top = queue.peek_min_ref()
    ref priority = queue.priority_of_ref(1)
    assert_equal(top.id, 2)
    assert_equal(top.priority, "b")
    assert_equal(priority, "z")
    queue.insert(0, String("a"))
    assert_equal(queue.peek_min_ref().id, 0)
    with assert_raises():
        _ = queue.priority_of_ref(-1)
    var empty = IndexedPriorityQueue[String](3, entries[1:1])
    with assert_raises():
        _ = empty.priority_of_ref(2)
    with assert_raises():
        _ = empty.peek_min_ref()


def test_textbook_names() raises:
    var queue = IndexedPriorityQueue[Int](5)
    for id in range(5):
        queue.insert(id, 10 * id + 10)
    queue.decrease_key(4, 5)
    queue.decrease_key(4, 5)
    with assert_raises():
        queue.decrease_key(3, 41)
    with assert_raises():
        queue.decrease_key(5, 0)
    queue.validate()
    assert_equal(queue.priority_of(3), 40)
    assert_equal(queue.minimum().id, 4)
    assert_equal(queue.delete(0).priority, 10)
    assert_equal(queue.extract_min().id, 4)
    assert_equal(queue.extract_min().id, 1)
    with assert_raises():
        queue.decrease_key(1, 0)
    queue.validate()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
