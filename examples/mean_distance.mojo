from datastructures import AdjacencyListGraph, mean_distance


def main() raises:
    var g = AdjacencyListGraph(3)
    g.add_edge(0, 1)
    g.add_edge(1, 2)
    var r = mean_distance(g)
    print(Int(r.reachable), Int(r.possible), r.mean.value())
    print(Bool(mean_distance(g, True).mean))
