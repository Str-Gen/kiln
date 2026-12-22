from datastructures import EulerLCA


def main() raises:
    var tree = EulerLCA([-1, 0, 0, 1, 1, -1])
    print(tree.lca(3, 4).value(), tree.distance(3, 2).value())
    print(Bool(tree.lca(0, 5)))
