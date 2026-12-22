from datastructures import CSRGraph, IsomorphismStatus, graph_isomorphism


def main() raises:
    var a = CSRGraph(4, [(0, 1), (0, 2), (2, 2), (0, 2)])
    var b = CSRGraph(4, [(1, 3), (1, 3), (1, 2), (3, 3)])
    var answer = graph_isomorphism(a, b, max_trials=64)
    if answer.status == IsomorphismStatus.isomorphic:
        print(answer.mapping)
    elif answer.status == IsomorphismStatus.exhausted:
        print("Trial limit reached")
    else:
        print("No bijection")
