from datastructures import IntPoint, KDTree, kd_nearest


def main() raises:
    var tree = KDTree([IntPoint(0, 1), IntPoint(-1, 0), IntPoint(3, 0)])
    var r = kd_nearest(tree, IntPoint(0, 0), 2)
    for item in r.neighbors:
        print(item.id, item.squared_distance)
