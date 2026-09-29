from datastructures import BTree


def main() raises:
    var tree = BTree[Int, 2]()
    for key in [8, 1, 9, 3, 7, 2, 6, 4, 5]:
        _ = tree.insert(key)
    _ = tree.remove(3)
    print(tree.to_list())
    print(len(tree), tree.minimum(), tree.maximum())
