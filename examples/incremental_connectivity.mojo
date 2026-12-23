"""Apply a validated batch and continue with single edges."""
from datastructures import DisjointSet, UndirectedEdge, connect_edges


def main() raises:
    comptime Edge = UndirectedEdge
    var live = DisjointSet(5)
    var log: List[Edge] = [Edge(0, 3), Edge(3, 0), Edge(3, 2), Edge(4, 4)]
    print("joins", connect_edges(live, log[:]))
    _ = live.merge(1, 2)
    print("size", live.size(0), "components", live.component_count())
    print("connected", live.same(0, 4))
