"""Connected directed workloads with different update counts."""
from datastructures import WeightedEdge


def addressable_edges(n: Int, dense: Bool) -> List[WeightedEdge]:
    var edges = List[WeightedEdge]()
    for i in range(n - 1):
        for j in range(i + 2, min(n, i + (34 if dense else 4))):
            edges.append(WeightedEdge(i, j, Int64(3 * n - 2 * i)))
        edges.append(WeightedEdge(i, i + 1, 1))
    return edges^


def distance_checksum(distances: List[Int64]) -> UInt64:
    var total = UInt64(0)
    for i in range(len(distances)):
        total += UInt64(i + 1) * UInt64(distances[i])
    return total
