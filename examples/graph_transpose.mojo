"""Look up edge payloads through a transposed adjacency row."""
from datastructures import CSRGraph, GraphTranspose


def main() raises:
    var g = CSRGraph(3, [(2, 1), (0, 1), (2, 1), (1, 0)])
    # Payloads follow original vertex order, then outgoing row order.
    var names: List[String] = ["A", "B", "C", "D"]
    var reverse = GraphTranspose(g)
    for i in range(reverse.graph().out_degree(1)):
        var u = reverse.graph().neighbor_at(1, i)
        print(u, "-> 1", names[reverse.original_position(1, i)])
