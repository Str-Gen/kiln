from datastructures import CapacityEdge, DimacsFlow, write_dimacs


def main() raises:
    var g = DimacsFlow(
        3,
        0,
        2,
        [CapacityEdge(0, 1, 7), CapacityEdge(0, 1, 2), CapacityEdge(1, 2, 9)],
    )
    print(write_dimacs(g), end="")
