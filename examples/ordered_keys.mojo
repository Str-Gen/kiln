from datastructures import BinarySearchTree


def main() raises:
    var tree = BinarySearchTree[Int]()
    for key in [8, 3, 10, 1, 6, 14, 4, 7, 13]:
        _ = tree.insert(key)
    print("contains 6:", 6 in tree)
    _ = tree.remove(8)
    print("ascending:", tree.to_list())
    print("minimum:", tree.minimum(), "maximum:", tree.maximum())
