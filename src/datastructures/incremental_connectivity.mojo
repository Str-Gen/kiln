"""Insertion-only undirected batches. See docs/blue1/incremental_connectivity.md."""

from std.collections import ImmSpan
from .disjoint_set import DisjointSet
from .undirected_components import UndirectedEdge


def connect_edges(
    mut sets: DisjointSet, edges: ImmSpan[UndirectedEdge, _]
) raises -> Int:
    """Insert a borrowed batch. Return component count decrease, zero if empty.

    Validate all endpoints before any change, including path compression.
    For V vertices and M edges use O(1+M alpha(V)) amortized time and
    O(1) scratch. A loop or redundant edge has no effect on the partition.
    """
    for edge in edges:
        sets._check_index(edge.u)
        sets._check_index(edge.v)
    var before = sets.component_count()
    for edge in edges:
        _ = sets.merge(edge.u, edge.v)
    return before - sets.component_count()
