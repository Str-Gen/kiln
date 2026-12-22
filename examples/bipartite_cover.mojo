from datastructures import BipartiteEdge, bipartite_cover, hopcroft_karp


def main() raises:
    var g: List[BipartiteEdge] = [
        BipartiteEdge(0, 0),
        BipartiteEdge(1, 0),
        BipartiteEdge(2, 1),
    ]
    var m = hopcroft_karp(3, 2, g)
    var c = bipartite_cover(3, 2, g, m.pairs)
    print(c.left, c.right)
