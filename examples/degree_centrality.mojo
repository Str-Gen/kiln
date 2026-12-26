"""Count links in either direction, including repeated links and loops."""
from datastructures import CSRGraph, degree_centrality, filtered_graph


def main() raises:
    var g = CSRGraph(4, [(0, 1), (0, 1), (1, 1), (2, 0)])
    var mask: List[Bool] = [True, False, True, True]
    var degrees = degree_centrality(filtered_graph(g, mask))
    for v in range(g.vertex_count()):
        print(
            v,
            degrees.in_degree[v],
            degrees.out_degree[v],
            degrees.total_degree(v),
        )
