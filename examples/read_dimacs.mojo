from datastructures import read_dimacs, max_flow


def main() raises:
    var g = read_dimacs("p max 3 3\nn 1 s\nn 3 t\na 1 2 4\na 2 3 6\na 1 3 1\n")
    print(max_flow(g.vertex_count, g.edges, g.source, g.sink).value)
