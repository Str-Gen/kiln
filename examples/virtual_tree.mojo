from datastructures import EulerLCA, virtual_tree


def main() raises:
    var index = EulerLCA([-1, 0, 0, 1, 1, 2, -1])
    var tree = virtual_tree(index, [3, 4, 5, 6, 6])
    print(tree.vertices)
    print(tree.parents)
    print(tree.lengths)
