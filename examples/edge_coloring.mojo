"""Schedule pairwise meetings so no participant is double booked."""
from datastructures import SimpleUndirectedGraph, UndirectedEdge, edge_coloring


def main() raises:
    var pairs = List[UndirectedEdge]()
    for u in range(5):
        for v in range(u + 1, 5):
            pairs.append(UndirectedEdge(u, v))
    var schedule = edge_coloring(SimpleUndirectedGraph(5, pairs))
    print("Rounds", schedule.color_count)
    for i in range(len(schedule.edges)):
        ref pair = schedule.edges[i]
        print(schedule.colors[i], pair.u, pair.v)
