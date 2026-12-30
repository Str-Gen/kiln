"""Time graph snapshot construction separately from property transport."""

from std.benchmark import keep
from datastructures import (
    CSRGraph,
    GraphCopy,
    induced_graph,
    reachable_graph,
    relabel_graph,
)
from value_timing import header, measure


def _check(copy: GraphCopy) raises -> UInt64:
    keep(copy)
    ref g = copy.graph()
    var i = g.vertex_count() // 2
    var e = g.edge_count() // 2
    var h = UInt64(g.vertex_count()) * 65599 + UInt64(g.edge_count())
    h = h * 65599 + UInt64(copy.vertices()[i])
    h = h * 65599 + UInt64(copy.positions()[e])
    h = h * 65599 + UInt64(g.neighbor_at(i, 0))
    return h


def _properties[
    width: Int
](copy: GraphCopy, rows: List[Int], arcs: List[Int], reps: Int) raises:
    def gather() raises {copy, rows, arcs} -> UInt64:
        var a = copy.vertex_properties[width](rows)
        var b = copy.edge_properties[width](arcs)
        keep(a)
        keep(b)
        return UInt64(a[len(a) // 2]) * 65599 + UInt64(b[len(b) // 2])

    for sample in range(-2, 7):
        measure(3, len(rows), width, sample, gather, repetitions=reps)


def _case(n: Int) raises:
    var labels = List[Int]()
    var selected = List[Int]()
    var arcs = List[Tuple[Int, Int]]()
    var rows = List[Int]()
    var edges = List[Int]()
    var split = (2 * n + 2) // 3
    for u in range(n):
        var start = 0 if u < split else split
        var count = split if u < split else n - split
        var v = start + (u - start + 1) % count
        arcs.append((u, u))
        arcs.append((u, v))
        arcs.append((u, v))
        arcs.append((u, start + (5 * (u - start) + 3) % count))
        labels.append((2 * u + n - 1) % n)
        if u % 2 == 0:
            selected.append(n - u - 1)
        rows.append(31 * u + 7)
    for i in range(len(arcs)):
        edges.append(101 * i + 13)
    var g = CSRGraph(n, arcs)
    var reps = max(1, 8192 // n)

    def complete() raises {g, labels} -> UInt64:
        return _check(relabel_graph(g, labels))

    def filtered() raises {g, selected} -> UInt64:
        return _check(induced_graph(g, selected))

    def reachable() raises {g} -> UInt64:
        return _check(reachable_graph(g, 0))

    for sample in range(-2, 7):
        measure(0, n, 1, sample, complete, repetitions=reps)
        measure(1, n, 1, sample, filtered, repetitions=reps)
        measure(2, n, 1, sample, reachable, repetitions=reps)

    var copy = reachable_graph(g, 0)
    comptime for p in range(5):
        _properties[1 << p](copy, rows, edges, reps)


def main() raises:
    header()
    for n in [7, 65, 257, 4099, 65539]:
        _case(n)
