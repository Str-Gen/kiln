"""Use literal path separators and distinguish absent from empty."""
from datastructures import PropertyPath, PropertyTree


def main() raises:
    var tree = PropertyTree()
    var key = PropertyPath("server/listen.port", separator="/")
    _ = tree.put(key, "8000")
    _ = tree.add(key, "8001")
    print(tree.get(key).value())
    var missing = tree.get(PropertyPath("server.name"))
    print(Bool(missing))
