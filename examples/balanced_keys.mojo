from datastructures import RedBlackTree


def main() raises:
    var tree = RedBlackTree[Int]()
    # Sorted input stays logarithmic-height through rotations and recoloring.
    for key in range(12):
        _ = tree.insert(key)
    _ = tree.remove(5)
    print("contains 5:", 5 in tree)
    print("ascending:", tree.to_list())
    print("minimum:", tree.minimum(), "maximum:", tree.maximum())
    var snapshot = tree.copy()
    tree.clear()
    print("copy after clearing original:", snapshot.to_list())
