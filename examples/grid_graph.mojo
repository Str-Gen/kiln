from datastructures import GridGraph, breadth_first_search


def main() raises:
    var g = GridGraph(2, 5, True, True)
    var source = g.vertex(0, 0)
    print(g.out_degree(source))
    print(breadth_first_search(g, source).distances)
