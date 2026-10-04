"""Condense dependencies and solve Boolean choices."""
from datastructures import (
    AdjacencyListGraph,
    strongly_connected_components,
    TwoSAT,
)


def main() raises:
    var graph = AdjacencyListGraph(4)
    graph.add_edge(0, 1)
    graph.add_edge(1, 0)
    graph.add_edge(1, 2)
    graph.add_edge(2, 3)
    var scc = strongly_connected_components(graph.to_csr())
    print("Component IDs:", scc.component_ids)
    for source in range(scc.condensation.vertex_count()):
        print(
            "Component",
            source,
            "has successors:",
            scc.condensation.neighbors(source),
        )

    var choices = TwoSAT(2)
    choices.add_clause(1, 2)  # At least one choice.
    choices.add_clause(-1, -2)  # At most one choice.
    choices.add_clause(1, 1)  # Require the first choice.
    var assignment = choices.solve()
    if assignment:
        print("Assignment:", assignment.value())
    choices.add_clause(2, 2)
    if not choices.solve():
        print("Both required choices are incompatible: unsatisfiable")
