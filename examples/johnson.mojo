from datastructures import WeightedEdge, johnson


def main() raises:
    var routes = johnson(3, [WeightedEdge(0, 1, -2)])
    print(routes.distances[1], len(routes.path(1, 0)))
