from datastructures import KDTree, IntPoint, IntRect


def main() raises:
    var tree = KDTree([IntPoint(0, 0), IntPoint(-2, 3), IntPoint(0, 0)])
    var r = tree.range_query(IntRect(0, 0, 0, 0))
    print(r.ids, tree.height())
