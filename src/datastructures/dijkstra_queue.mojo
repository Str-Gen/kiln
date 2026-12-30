"""Vertex priority queues for shortest paths and spanning trees.

Import a policy to choose the queue behind an algorithm: the Fibonacci queue
gives O(E+V log V) searches, the indexed binary heap O((V+E) log V).
"""

from std.sys import size_of
from .addressable_fibonacci_heap import AddressableFibonacciHeap
from .indexed_priority_queue import IndexedPriorityQueue, PriorityEntry

comptime _Priority = Copyable & Deinitable & Comparable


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


trait VertexQueue(Deinitable, Movable, Sized):
    """Own at most one priority per vertex, for any ordered priority type.

    Same laws as DijkstraQueue without its sign restriction. Pop by priority
    then ascending ID. A drained queue can be filled again.
    """

    comptime Priority: _Priority

    def __init__(out self, vertices: Int) raises:
        ...

    def improve(mut self, vertex: Int, var priority: Self.Priority) raises:
        ...

    def min_priority(self) raises -> Self.Priority:
        ...

    def pop_min(mut self) raises -> PriorityEntry[Self.Priority]:
        ...


trait VertexQueuePolicy:
    """Choose a VertexQueue for whichever priority type an algorithm needs.

    Queue[T].Priority must be T. IndexedDijkstraQueue and
    FibonacciDijkstraQueue are the built-in policies.
    """

    comptime Queue[T: _Priority]: VertexQueue


struct IndexedVertexQueue[T: _Priority](VertexQueue):
    """Dense indexed binary heap. O(V+1) space and O(log(V+1)) amortized updates.
    """

    comptime Priority = Self.T
    var _queue: IndexedPriorityQueue[Self.T]

    def __init__(out self, vertices: Int) raises:
        """Create an empty queue for [0,vertices) in O(vertices+1)."""
        self._queue = IndexedPriorityQueue[Self.T](vertices)

    def __len__(self) -> Int:
        """Count entries in O(1)."""
        return len(self._queue)

    def improve(mut self, vertex: Int, var priority: Self.T) raises:
        """Reject invalid IDs and non-improvements before mutation."""
        self._queue._insert_or_decrease(vertex, priority)

    def min_priority(self) raises -> Self.T:
        """Copy the smallest priority in O(1). Raise if empty."""
        return self._queue.peek_min_ref().priority.copy()

    def pop_min(mut self) raises -> PriorityEntry[Self.T]:
        """Remove the first vertex in O(log(V+1)). Raise if empty."""
        var id = self._queue.peek_min_ref().id
        return self._queue._remove_retaining_capacity(id)


def _nearer[T: _Priority](a: PriorityEntry[T], b: PriorityEntry[T]) -> Bool:
    if a.priority < b.priority:
        return True
    if b.priority < a.priority:
        return False
    return a.id < b.id


struct FibonacciVertexQueue[T: _Priority](VertexQueue):
    """Addressable Fibonacci queue. O(V+1) space and amortized O(1) updates."""

    comptime Priority = Self.T
    comptime _Heap = AddressableFibonacciHeap[
        PriorityEntry[Self.T], _nearer[Self.T]
    ]
    var _heap: Self._Heap
    # Only this queue can remove a node. Clear its slot when popping,
    # before any insertion can reuse it. No slot escapes through the API.
    var _slots: List[Int]

    def __init__(out self, vertices: Int) raises:
        """Create an empty queue for [0,vertices) in O(vertices+1)."""
        if vertices < 0 or vertices > Int.max // size_of[Int]():
            raise Error("invalid vertex queue size")
        self._heap = Self._Heap()
        self._heap._arena._check_additional(vertices)
        self._slots = List[Int](length=vertices, fill=-1)

    def __len__(self) -> Int:
        """Count entries in O(1)."""
        return len(self._heap)

    def improve(mut self, vertex: Int, var priority: Self.T) raises:
        """Reject invalid IDs and non-improvements before mutation."""
        if vertex < 0 or vertex >= len(self._slots):
            raise Error("vertex outside queue")
        var i = self._slots[vertex]
        if i == -1:
            var entry = PriorityEntry[Self.T](vertex, priority^)
            self._slots[vertex] = self._heap.push(entry^)._slot
            return
        if not priority < self._heap._node(i).value.priority:
            raise Error("expected a smaller priority")
        self._heap._improve(i, PriorityEntry[Self.T](vertex, priority^))

    def min_priority(self) raises -> Self.T:
        """Copy the smallest priority in O(1). Raise if empty."""
        return self._heap.peek().priority.copy()

    def pop_min(mut self) raises -> PriorityEntry[Self.T]:
        """Remove the first vertex in amortized O(log(V+1)). Raise if empty."""
        var entry = self._heap.pop()
        self._slots[entry.id] = -1
        return entry^


struct IndexedDijkstraQueue(DijkstraQueue, VertexQueuePolicy):
    """Dense indexed binary heap. O(V+1) space and O(log(V+1)) amortized updates.
    """

    comptime Queue[T: _Priority]: VertexQueue = IndexedVertexQueue[T]
    var _queue: IndexedVertexQueue[Int64]

    def __init__(out self, vertices: Int) raises:
        """Create an empty queue for [0,vertices) in O(vertices+1)."""
        self._queue = IndexedVertexQueue[Int64](vertices)

    def __len__(self) -> Int:
        """Count entries in O(1)."""
        return len(self._queue)

    def improve(mut self, vertex: Int, distance: Int64) raises:
        """Reject invalid IDs, negative distances and non-improvements before mutation.
        """
        if distance < 0:
            raise Error("negative distance")
        self._queue.improve(vertex, distance)

    def pop_min(mut self) raises -> PriorityEntry[Int64]:
        """Remove the nearest vertex in O(log(V+1)). Raise if empty."""
        return self._queue.pop_min()


struct FibonacciDijkstraQueue(DijkstraQueue, VertexQueuePolicy):
    """Addressable Fibonacci queue. O(V+1) space and amortized O(1) updates."""

    comptime Queue[T: _Priority]: VertexQueue = FibonacciVertexQueue[T]
    var _queue: FibonacciVertexQueue[Int64]

    def __init__(out self, vertices: Int) raises:
        """Create an empty queue for [0,vertices) in O(vertices+1)."""
        self._queue = FibonacciVertexQueue[Int64](vertices)

    def __len__(self) -> Int:
        """Count entries in O(1)."""
        return len(self._queue)

    def improve(mut self, vertex: Int, distance: Int64) raises:
        """Reject invalid IDs, negative distances and non-improvements before mutation.
        """
        if distance < 0:
            raise Error("negative distance")
        self._queue.improve(vertex, distance)

    def pop_min(mut self) raises -> PriorityEntry[Int64]:
        """Remove the nearest vertex in amortized O(log(V+1)). Raise if empty.
        """
        return self._queue.pop_min()


struct _PolicyQueue[T: _Priority, Policy: VertexQueuePolicy](Movable, Sized):
    # A policy fixes Queue[T].Priority = T by law, which the type system
    # cannot state. Confine the conversions to this adapter.
    comptime _Queue = Self.Policy.Queue[Self.T]
    var _queue: Self._Queue

    def __init__(out self, vertices: Int) raises:
        self._queue = Self._Queue(vertices)

    def __len__(self) -> Int:
        return len(self._queue)

    def improve(mut self, vertex: Int, var priority: Self.T) raises:
        self._queue.improve(vertex, rebind_var[Self._Queue.Priority](priority^))

    def min_priority(self) raises -> Self.T:
        return rebind_var[Self.T](self._queue.min_priority())

    def pop_min(mut self) raises -> PriorityEntry[Self.T]:
        return rebind_var[PriorityEntry[Self.T]](self._queue.pop_min())
