"""Queue policies for Dijkstra's algorithm with deterministic ties."""

from std.sys import size_of
from .addressable_fibonacci_heap import AddressableFibonacciHeap
from .indexed_priority_queue import IndexedPriorityQueue, PriorityEntry


trait DijkstraQueue(Deinitable, Movable, Sized):
    """Own at most one nonnegative tentative distance per vertex.

    Start empty. len counts present vertices. Insert an absent vertex or
    strictly improve a present one. Pop by distance then ascending ID.
    Dijkstra calls improve only on valid inputs and never pops an empty
    queue. A custom queue must preserve these invariants.
    """

    def __init__(out self, vertices: Int) raises:
        ...

    def improve(mut self, vertex: Int, distance: Int64) raises:
        ...

    def pop_min(mut self) raises -> PriorityEntry[Int64]:
        ...


struct IndexedDijkstraQueue(DijkstraQueue):
    """Dense indexed binary heap. O(V+1) space and O(log(V+1)) amortized updates.
    """

    var _queue: IndexedPriorityQueue[Int64]

    def __init__(out self, vertices: Int) raises:
        """Create an empty queue for [0,vertices) in O(vertices+1)."""
        self._queue = IndexedPriorityQueue[Int64](vertices)

    def __len__(self) -> Int:
        """Count entries in O(1)."""
        return len(self._queue)

    def improve(mut self, vertex: Int, distance: Int64) raises:
        """Reject invalid IDs, negative distances and non-improvements before mutation.
        """
        if distance < 0:
            raise Error("negative distance")
        self._queue._insert_or_decrease(vertex, distance)

    def pop_min(mut self) raises -> PriorityEntry[Int64]:
        """Remove the nearest vertex in O(log(V+1)). Raise if empty."""
        var id = self._queue.peek_min_ref().id
        return self._queue._remove_retaining_capacity(id)


def _nearer(a: PriorityEntry[Int64], b: PriorityEntry[Int64]) -> Bool:
    return a.priority < b.priority or (a.priority == b.priority and a.id < b.id)


struct FibonacciDijkstraQueue(DijkstraQueue):
    """Addressable Fibonacci queue. O(V+1) space and amortized O(1) updates."""

    comptime _Heap = AddressableFibonacciHeap[PriorityEntry[Int64], _nearer]
    var _heap: Self._Heap
    # Only this queue can remove a node. Clear its slot when popping,
    # before any insertion can reuse it. No slot escapes through the API.
    var _slots: List[Int]

    def __init__(out self, vertices: Int) raises:
        """Create an empty queue for [0,vertices) in O(vertices+1)."""
        if vertices < 0 or vertices > Int.max // size_of[Int]():
            raise Error("invalid Dijkstra queue size")
        self._heap = Self._Heap()
        self._heap._arena._check_additional(vertices)
        self._slots = List[Int](length=vertices, fill=-1)

    def __len__(self) -> Int:
        """Count entries in O(1)."""
        return len(self._heap)

    def improve(mut self, vertex: Int, distance: Int64) raises:
        """Reject invalid IDs, negative distances and non-improvements before mutation.
        """
        if vertex < 0 or vertex >= len(self._slots):
            raise Error("vertex outside queue")
        if distance < 0:
            raise Error("negative distance")
        var entry = PriorityEntry[Int64](vertex, distance)
        var i = self._slots[vertex]
        if i != -1:
            if distance >= self._heap._node(i).value.priority:
                raise Error("expected a smaller distance")
            self._heap._improve(i, entry^)
        else:
            self._slots[vertex] = self._heap.push(entry^)._slot

    def pop_min(mut self) raises -> PriorityEntry[Int64]:
        """Remove the nearest vertex in amortized O(log(V+1)). Raise if empty.
        """
        var entry = self._heap.pop()
        self._slots[entry.id] = -1
        return entry^
