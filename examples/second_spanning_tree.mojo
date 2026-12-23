from datastructures import WeightedEdge, second_spanning_tree


def main() raises:
    var g: List[WeightedEdge] = [
        WeightedEdge(0, 1, 1),
        WeightedEdge(1, 2, 2),
        WeightedEdge(2, 0, 2),
    ]
    var r = second_spanning_tree(3, g)
    if r:
        print(r.value().minimum, r.value().alternative, Int(r.value().weight))
