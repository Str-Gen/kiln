from datastructures import CSRGraph, filtered_graph


def main() raises:
    var g = CSRGraph(3, [(1, 0), (0, 1), (0, 1), (2, 2)])
    var keep: List[Bool] = [False, True, True, False]
    var view = filtered_graph(g, keep)
    for u in range(view.vertex_count()):
        for edge in view.edges(u):
            print(u, edge.destination, edge.edge_id)
