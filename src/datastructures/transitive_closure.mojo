"""Bitset Warshall. See docs/blue1/transitive_closure.md."""
from std.sys import size_of
from .graph import DirectedGraph
from .dynamic_bitset import DynamicBitSet


def _check_reachability_size(n: Int) raises:
    # Check the directory and all backing words before the first allocation.
    # Division avoids forming n * ceil(n/64) in the caller's integer type.
    if n < 0:
        raise Error("negative vertex count")
    var words = n // 64 + Int(n % 64 != 0)
    var row_bytes = size_of[DynamicBitSet]() + words * size_of[UInt64]()
    if n > Int.max // row_bytes:
        raise Error("reachability matrix too large")


def transitive_closure[
    G: DirectedGraph
](graph: G, reflexive: Bool = False) raises -> List[DynamicBitSet]:
    var n = graph.vertex_count()
    _check_reachability_size(n)
    var rows = List[DynamicBitSet](capacity=n)
    for i in range(n):
        var row = DynamicBitSet(n)
        if reflexive:
            row.set(i)
        for j in range(graph.out_degree(i)):
            row.set(graph.neighbor_at(i, j))
        rows.append(row^)
    for k in range(n):
        for i in range(n):
            if i != k and rows[i].test(k):
                var merged = rows[i] | rows[k]
                rows[i] = merged^
    return rows^
