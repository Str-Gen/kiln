from datastructures import CSRGraph, immediate_dominators


def main() raises:
    # Both arms of the branch must pass through 3 to reach the loop.
    var graph = CSRGraph(
        6, [(0, 1), (0, 2), (1, 3), (2, 3), (3, 4), (4, 3), (5, 4)]
    )
    print(immediate_dominators(graph, 0))  # [0, 0, 0, 0, 3, -1]
