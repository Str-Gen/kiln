"""Write duplicate keys and mixed values without flattening the tree."""
from datastructures import PropertyTree, write_property_info


def main() raises:
    var tree = PropertyTree()
    var target = tree.append(tree.root(), "service", "main")
    _ = tree.append(target, "host", "eu west")
    _ = tree.append(target, "host", "ap;south")
    _ = tree.append(target, "#note", "keep\nboth")
    print(write_property_info[32](tree, indent=2), end="")
