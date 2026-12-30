"""Change first-match order without replacing the stored nodes."""

from datastructures import PropertyTree, PropertyPath


def main() raises:
    var tree = PropertyTree()
    var root = tree.root()
    var first = tree.append(root, "color", "blue")
    _ = tree.append(root, "color", "green")
    tree.reverse_children(root)
    print(tree.get(PropertyPath("color")).value())
    print(tree.value(first))
