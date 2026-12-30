"""Sort a queue stably by numeric priority, then by name."""

from datastructures import PropertyTree


def priority(name: String, value: String) raises -> Int:
    return Int(value)


def main() raises:
    var tree = PropertyTree()
    var root = tree.root()
    _ = tree.append(root, "ship", "10")
    _ = tree.append(root, "test", "2")
    _ = tree.append(root, "build", "2")
    tree.sort_children(root, key=priority, less=lambda a, b: a < b)
    print(tree.key(tree.child(root, 0)))
    tree.sort_children(root)
    print(tree.key(tree.child(root, 0)))
