"""End-to-end ownership work, queue updates and deterministic shortest paths."""
from std.benchmark import black_box, keep
from std.testing import assert_equal
from datastructures import (
    LinkedDeque,
    SpaceOptimizedBuffer,
    AddressableFibonacciHeap,
    SlotKey,
    DijkstraQueue,
    IndexedDijkstraQueue,
    FibonacciDijkstraQueue,
    dijkstra,
)
from addressable_inputs import addressable_edges, distance_checksum
from value_timing import header, measure


def _less(a: Int, b: Int) -> Bool:
    return a < b


def _transfer(n: Int) raises -> UInt64:
    var source = LinkedDeque[Int]()
    var dst = LinkedDeque[Int]()
    for i in range(n):
        _ = source.append(i)
    var anchor = dst.append(n)
    var first = source.front_key()
    var keys = dst.transfer_before(anchor^, source, first, None)
    keep(keys)
    var total = UInt64(0)
    for i in range(n + 1):
        total += UInt64(i + 1) * UInt64(dst.popleft())
    return total


def _buffer(n: Int) raises -> UInt64:
    var q = SpaceOptimizedBuffer[Int](n, min_capacity=1)
    for i in range(n):
        _ = q.append(i)
    var total = UInt64(0)
    for i in range(n, 2 * n):
        if i % 2:
            total += UInt64(i + 1) * UInt64(q.appendleft(i).value())
        else:
            total += UInt64(i + 1) * UInt64(q.append(i).value())
    for i in range(n):
        total += UInt64(i + 1) * UInt64(q.popleft())
    return total + UInt64(q.reserved_capacity())


def _heap(n: Int) raises -> UInt64:
    var h = AddressableFibonacciHeap[Int, _less]()
    var keys = List[SlotKey](capacity=n)
    for i in range(n):
        keys.append(h.push(2 * n + (37 * i) % n))
    var total = UInt64(h.pop())
    for i in range(2, n, 2):
        h.increase(keys[i], n - i)
    for i in range(1, n):
        total += UInt64(i + 1) * UInt64(h.pop())
    return total


def _updates[Q: DijkstraQueue](n: Int) raises -> UInt64:
    var q = Q(n)
    for i in range(n):
        q.improve(i, Int64(n + i))
    var total = UInt64(q.pop_min().priority)
    for i in range(1, n):
        q.improve(i, Int64(n - i))
    for i in range(1, n):
        var entry = q.pop_min()
        total += UInt64(i + 1) * UInt64(entry.priority) + UInt64(entry.id)
    return total


def _graphs(n: Int, dense: Bool) raises:
    var edges = addressable_edges(n, dense)

    def indexed() raises {n, edges} -> UInt64:
        var result = dijkstra(n, edges, black_box(0))
        keep(result.parents)
        keep(result.parent_edges)
        return distance_checksum(result.distances)

    def fibonacci() raises {n, edges} -> UInt64:
        var result = dijkstra[FibonacciDijkstraQueue](n, edges, black_box(0))
        keep(result.parents)
        keep(result.parent_edges)
        return distance_checksum(result.distances)

    var expected = UInt64((n - 1) * n * (n + 1) // 3)
    assert_equal(indexed(), expected)
    assert_equal(fibonacci(), expected)
    for sample in range(-2, 7):
        if sample % 2:
            measure(4 + Int(dense), n, 2, sample, fibonacci)
            measure(4 + Int(dense), n, 1, sample, indexed)
        else:
            measure(4 + Int(dense), n, 1, sample, indexed)
            measure(4 + Int(dense), n, 2, sample, fibonacci)


def _containers(n: Int) raises:
    def transfer() raises {n} -> UInt64:
        return _transfer(black_box(n))

    def buffer() raises {n} -> UInt64:
        return _buffer(black_box(n))

    def heap() raises {n} -> UInt64:
        return _heap(black_box(n))

    def indexed() raises {n} -> UInt64:
        return _updates[IndexedDijkstraQueue](black_box(n))

    def fibonacci() raises {n} -> UInt64:
        return _updates[FibonacciDijkstraQueue](black_box(n))

    assert_equal(indexed(), fibonacci())
    for sample in range(-2, 7):
        measure(0, n, 1, sample, transfer)
        measure(1, n, 1, sample, buffer)
        measure(2, n, 1, sample, heap)
        measure(3, n, 1, sample, indexed)
        measure(3, n, 2, sample, fibonacci)


def main() raises:
    header()
    for n in [31, 257, 2053]:
        _containers(n)
        _graphs(n, False)
        _graphs(n, True)
