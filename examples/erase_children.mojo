"""Remove repeated tags together with their nested properties."""

from datastructures import PropertyTree


def main() raises:
    var tree = PropertyTree()
    var root = tree.root()
    var tag = tree.append(root, "tag", "old")
    var label = tree.append(tag, "label", "v1")
    var keep = tree.append(root, "name", "file")
    _ = tree.append(root, "tag", "new")
    print(tree.erase_children(root, "tag"))
    print(tree.contains(label), tree.value(keep))
