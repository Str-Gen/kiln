from datastructures import LazyPathSums


def main() raises:
    var tree = LazyPathSums([-1, 0, 0, 2], [5, 4, 0, -1])
    tree.add(1, 3, 7)
    print(Int(tree.query(3, 0)))
    print(Int(tree.get(1)))
