"""Owning dense-ID min-heap; see docs/indexed-priority-queue.md."""
from std.collections import ImmSpan, Span
from std.sys import size_of


@fieldwise_init
struct PriorityEntry[T: Copyable & Deinitable](Copyable, Movable):
    """Independent result/input record: dense integer ID and owned priority."""

    var id: Int
    var priority: Self.T


struct IndexedPriorityQueue[T: Copyable & Deinitable & Comparable](
    Copyable, Movable, Sized
):
    """Min-heap ordered by priority then ascending ID, using only priority <.

    IDs belong to [0,U). Priorities require a stable strict weak ordering and
    independent copy semantics. Priorities and the minimum entry can also be
    borrowed read-only. Heap work is
    logarithmic; geometric buffer resizing is separately amortized O(1).
    Position storage is O(U), heap capacity O(n+1). See the full contract.
    """

    var _heap: List[PriorityEntry[Self.T]]
    var _positions: List[Int]

    def __init__(out self, universe_size: Int) raises:
        """Create an empty fixed universe in O(U+1); reject invalid sizes."""
        comptime MAX_INT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
        if universe_size < 0 or universe_size > MAX_INT // size_of[Int]():
            raise Error("invalid ID universe size")
        if universe_size > MAX_INT // size_of[PriorityEntry[Self.T]]():
            raise Error("heap allocation size is not representable")
        self._positions = List[Int](length=universe_size, fill=-1)
        self._heap = List[PriorityEntry[Self.T]]()

    def __init__(
        out self, universe_size: Int, entries: List[PriorityEntry[Self.T]]
    ) raises:
        """Borrow a list and heapify in O(U+n+1); invalid IDs raise."""
        self = Self(universe_size, Span(entries))

    def __init__(
        out self, universe_size: Int, entries: ImmSpan[PriorityEntry[Self.T], _]
    ) raises:
        """Copy unique entries and heapify in O(U+n+1), including empty input.

        Invalid/duplicate IDs raise. The borrowed input is never changed.
        """
        self = Self(universe_size)
        if len(entries) > universe_size:
            raise Error("more entries than IDs")
        self._heap.reserve(len(entries))
        for i in range(len(entries)):
            var id = entries[i].id
            self._check_id(id)
            if self._positions[id] != -1:
                raise Error("duplicate ID")
            self._positions[id] = i
            self._heap.append(entries[i].copy())
        for i in range(len(self) // 2 - 1, -1, -1):
            self._sift_down(i)

    def __len__(self) -> Int:
        """Live entry count in O(1)."""
        return len(self._heap)

    def universe_size(self) -> Int:
        """Fixed ID-universe size U in O(1)."""
        return len(self._positions)

    def _check_id(self, id: Int) raises:
        if id < 0 or id >= self.universe_size():
            raise Error("ID outside universe")

    def contains(self, id: Int) raises -> Bool:
        """O(1) membership; invalid IDs raise, valid absent IDs return False."""
        self._check_id(id)
        return self._positions[id] != -1

    def _position(self, id: Int) raises -> Int:
        self._check_id(id)
        var pos = self._positions[id]
        if pos == -1:
            raise Error("missing ID")
        return pos

    def priority_of(self, id: Int) raises -> Self.T:
        """O(1) lookup plus priority copy; invalid/missing IDs raise."""
        return self.priority_of_ref(id).copy()

    def priority_of_ref(
        self, id: Int
    ) raises -> ref[self._heap[0].priority] Self.T:
        """Borrow a priority read-only in O(1); invalid or absent IDs raise.

        Finish using the reference before mutating, moving or destroying the queue.
        """
        return self._heap[self._position(id)].priority

    def peek_min(self) raises -> PriorityEntry[Self.T]:
        """Independent minimum copy in O(1) plus copy cost; empty raises."""
        return self.peek_min_ref().copy()

    def peek_min_ref(self) raises -> ref[self._heap[0]] PriorityEntry[Self.T]:
        """Borrow the minimum entry read-only in O(1); empty raises.

        Finish using the reference before mutating, moving or destroying the queue.
        """
        if len(self) == 0:
            raise Error("empty priority queue")
        return self._heap[0]

    def minimum(self) raises -> PriorityEntry[Self.T]:
        """Copy the minimum entry in O(1), as peek_min does. Empty raises."""
        return self.peek_min()

    def _before(self, a: Int, b: Int) -> Bool:
        if self._heap[a].priority < self._heap[b].priority:
            return True
        if self._heap[b].priority < self._heap[a].priority:
            return False
        return self._heap[a].id < self._heap[b].id

    def _swap(mut self, a: Int, b: Int):
        self._heap.swap_elements(a, b)
        self._positions[self._heap[a].id] = a
        self._positions[self._heap[b].id] = b

    def _sift_up(mut self, var pos: Int):
        while pos > 0:
            var parent = (pos - 1) // 2
            if not self._before(pos, parent):
                break
            self._swap(pos, parent)
            pos = parent

    def _sift_down(mut self, var pos: Int):
        # Test for an internal node before computing child indices.
        while pos < len(self) // 2:
            var child = 2 * pos + 1
            if child + 1 < len(self) and self._before(child + 1, child):
                child += 1
            if not self._before(child, pos):
                break
            self._swap(pos, child)
            pos = child

    def _repair(mut self, pos: Int):
        if pos > 0 and self._before(pos, (pos - 1) // 2):
            self._sift_up(pos)
        else:
            self._sift_down(pos)

    def insert(mut self, id: Int, priority: Self.T) raises:
        """Copy priority for absent id; invalid/duplicate IDs raise unchanged.

        O(log(n+1)) heap work; growth O(n) worst-case, O(1) amortized.
        """
        if self.contains(id):
            raise Error("duplicate ID")
        if len(self) == self._heap.capacity():
            var capacity = self._heap.capacity()
            var target = self.universe_size()
            if capacity <= target // 2:
                target = max(1, 2 * capacity)
            self._heap.reserve(target)
        self._positions[id] = len(self)
        self._heap.append(PriorityEntry[Self.T](id, priority.copy()))
        self._sift_up(len(self) - 1)

    def _insert_or_decrease(mut self, id: Int, priority: Self.T) raises:
        # Dijkstra only decreases priorities. A smaller value cannot
        # violate the order with either child, so skip downward repair.
        self._check_id(id)
        var pos = self._positions[id]
        if pos == -1:
            self.insert(id, priority)
        else:
            if not priority < self._heap[pos].priority:
                raise Error("expected a smaller priority")
            self._heap[pos].priority = priority.copy()
            self._sift_up(pos)

    def change_priority(mut self, id: Int, priority: Self.T) raises:
        """Copy replacement, repairing either direction in O(log(n+1)).

        Invalid/missing IDs raise unchanged. No heap-buffer allocation.
        """
        var pos = self._position(id)
        self._heap[pos].priority = priority.copy()
        self._repair(pos)

    def decrease_key(mut self, id: Int, priority: Self.T) raises:
        """Copy a priority no greater than the current one. O(log(n+1)).

        Invalid or missing IDs and greater priorities raise unchanged.
        """
        var pos = self._position(id)
        if self._heap[pos].priority < priority:
            raise Error("decrease_key would increase the priority")
        self._heap[pos].priority = priority.copy()
        self._sift_up(pos)

    def _compact(mut self):
        # Hysteresis keeps capacity O(n+1), with amortized constant relocation.
        if len(self) == 0:
            self._heap = List[PriorityEntry[Self.T]]()
        elif len(self) <= self._heap.capacity() // 4:
            var replacement = List[PriorityEntry[Self.T]](
                capacity=2 * len(self)
            )
            while len(self._heap) > 0:
                replacement.append(self._heap.pop())
            replacement.reverse()
            self._heap = replacement^

    def remove(mut self, id: Int) raises -> PriorityEntry[Self.T]:
        """Transfer removed entry; invalid/missing IDs raise unchanged.

        O(log(n+1)) heap work; shrinking O(n) worst-case, O(1) amortized.
        Removed IDs can immediately be reused.
        """
        var result = self._remove_retaining_capacity(id)
        self._compact()
        return result^

    def delete(mut self, id: Int) raises -> PriorityEntry[Self.T]:
        """Transfer the entry out, as remove does. O(log(n+1))."""
        return self.remove(id)

    def _remove_retaining_capacity(
        mut self, id: Int
    ) raises -> PriorityEntry[Self.T]:
        # Fixed-size graph workspaces reserve once and reuse across searches.
        var pos = self._position(id)
        var last = len(self) - 1
        if pos != last:
            self._swap(pos, last)
        var result = self._heap.pop()
        self._positions[id] = -1
        if pos < len(self):
            self._repair(pos)
        return result^

    def pop_min(mut self) raises -> PriorityEntry[Self.T]:
        """Transfer minimum; empty raises. Same bounds as remove."""
        if len(self) == 0:
            raise Error("empty priority queue")
        return self.remove(self._heap[0].id)

    def extract_min(mut self) raises -> PriorityEntry[Self.T]:
        """Transfer the minimum, as pop_min does. O(log(n+1)). Empty raises."""
        return self.pop_min()

    def clear(mut self):
        """Remove all entries, release heap capacity in O(n+1), retain U.

        Empty is a no-op; IDs are reusable. Previous results/copies survive.
        """
        for i in range(len(self)):
            self._positions[self._heap[i].id] = -1
        self._heap = List[PriorityEntry[Self.T]]()

    def validate(self) raises:
        """Check heap order and both mapping directions in O(U+n+1).

        Diagnostic only; not implicitly run by logarithmic operations.
        Raise Error if corrupted; no mutation or extra allocation.
        """
        for pos in range(len(self)):
            var id = self._heap[pos].id
            self._check_id(id)
            if self._positions[id] != pos:
                raise Error("heap-to-ID mapping mismatch")
            if pos > 0 and self._before(pos, (pos - 1) // 2):
                raise Error("heap order violated")
        for id in range(self.universe_size()):
            var pos = self._positions[id]
            if pos != -1:
                if pos < 0 or pos >= len(self):
                    raise Error("invalid mapped position")
                if self._heap[pos].id != id:
                    raise Error("ID-to-heap mapping mismatch")
