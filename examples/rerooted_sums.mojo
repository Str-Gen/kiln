from datastructures import RerootedSums


def main() raises:
    var tree = RerootedSums([-1, 0, 0, 1], [10, 20, 30, 40])
    print(Int(tree.query(1, 0)))
    print(Int(tree.query(1, 3)))
    print(Int(tree.query(3, 3)))
