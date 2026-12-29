"""Attach labels in physical order and use them in a different traversal."""
from datastructures import EdgePropertyMap, directed_euler_trail


def main() raises:
    var arcs: List[Tuple[Int, Int]] = [(0, 1), (0, 1), (1, 0), (1, 0)]
    var labels = EdgePropertyMap[String](
        [2, 0, 3, 1], ["back", "a", "b", "out"]
    )
    labels.put(1, "other")
    var walk = directed_euler_trail(2, arcs, 0)
    var trail = walk.take()
    for edge in trail.edge_ids:
        print(edge, labels.at(edge))
