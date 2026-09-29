from datastructures import OrderStatisticTree


def main() raises:
    var tree = OrderStatisticTree[Int]()
    for key in [40, 10, 30, 20, 50]:
        _ = tree.insert(key)
    print("median:", tree.select(len(tree) // 2))
    print("keys below 35:", tree.rank(35))
    _ = tree.remove(30)
    print("new upper median:", tree.select(len(tree) // 2))
