"""Find managers a fixed number of levels up in a reporting tree."""

from datastructures import LevelAncestor


def main() raises:
    # Vertex 0 leads everyone. Vertex 5 reports to 3, who reports to 1.
    var tree = LevelAncestor([-1, 0, 0, 1, 1, 3])
    print(tree.ancestor(5, 2).value())
    print(tree.ancestor_at_depth(5, 1).value())
    print(Bool(tree.ancestor(5, 4)))
