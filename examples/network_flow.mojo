"""Allocate two workers to two jobs via unit-capacity matching reduction."""

from datastructures import CapacityEdge, max_flow


def main() raises:
    # 0=source, 1/2=workers, 3/4=jobs, 5=sink.
    var edges: List[CapacityEdge] = [
        CapacityEdge(0, 1, 1),
        CapacityEdge(0, 2, 1),
        CapacityEdge(1, 3, 1),
        CapacityEdge(1, 4, 1),
        CapacityEdge(2, 3, 1),
        CapacityEdge(3, 5, 1),
        CapacityEdge(4, 5, 1),
    ]
    var result = max_flow(6, edges, 0, 5)
    print("Assigned jobs:", result.value)
    for i in range(2, 5):
        if result.edge_flows[i]:
            print("Worker", edges[i].source, "-> job", edges[i].destination - 2)
    print("Minimum cut edge indices:")
    for i in result.cut_edge_indices:
        print(i)
