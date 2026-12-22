from datastructures import UndirectedEdge, bipartite


def main() raises:
    var rivals: List[UndirectedEdge] = [
        UndirectedEdge(0, 1),
        UndirectedEdge(1, 2),
    ]
    print(bipartite(4, rivals).colors)
    rivals.append(UndirectedEdge(2, 0))
    print(bipartite(4, rivals).odd_cycle)
