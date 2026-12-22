from datastructures import UndirectedEdge, general_matching


def main() raises:
    var pairs = general_matching(
        4, [UndirectedEdge(0, 1), UndirectedEdge(1, 2), UndirectedEdge(2, 0)]
    )
    print(pairs[0], pairs[3])
