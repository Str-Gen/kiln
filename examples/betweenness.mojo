from datastructures import UndirectedEdge, betweenness


def main() raises:
    var links: List[UndirectedEdge] = [
        UndirectedEdge(0, 1),
        UndirectedEdge(1, 2),
    ]
    var score = betweenness(4, links)
    print(score[1], score[3])
