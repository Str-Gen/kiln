"""Assign two workers to two jobs at minimum total cost."""
from datastructures import CostEdge, min_cost_flow


def main() raises:
    # source=0, workers=1,2, jobs=3,4, sink=5
    var edges: List[CostEdge] = [
        CostEdge(0, 1, 1, 0),
        CostEdge(0, 2, 1, 0),
        CostEdge(1, 3, 1, 1),
        CostEdge(1, 4, 1, 2),
        CostEdge(2, 3, 1, 2),
        CostEdge(2, 4, 1, 100),
        CostEdge(3, 5, 1, 0),
        CostEdge(4, 5, 1, 0),
    ]
    var result = min_cost_flow(6, edges, 0, 5)
    print("Assignments:", result.value, "total cost:", result.total_cost)
    var limited = min_cost_flow(6, edges, 0, 5, flow_limit=Int64(1))
    print("One assignment costs:", limited.total_cost)
