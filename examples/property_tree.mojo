"""Keep entries in insertion order, including repeated names."""
from datastructures import PropertyTree


def main() raises:
    var tree = PropertyTree()
    var root = tree.root()
    var service = tree.append(root, "service", "api")
    _ = tree.append(service, "host", "west")
    _ = tree.append(service, "host", "east")
    for i in range(tree.child_count(service)):
        var child = tree.child(service, i)
        print(tree.key(child), tree.value(child))
