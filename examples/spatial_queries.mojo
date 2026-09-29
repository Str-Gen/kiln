from datastructures import BallTree
from datastructures.ball_tree import Point, distance


def main() raises:
    var points = List[Point[2]]()
    points.append(Point[2]([0.0, 0.0]))
    points.append(Point[2]([3.0, 4.0]))
    points.append(Point[2]([3.0, 4.0]))
    var tree = BallTree[2, 1](points)
    var query = Point[2]([0.0, 0.0])
    print("records:", len(tree), "nearest ID:", tree.nearest(query).id)
    for hit in tree.within_radius(query, distance(query, points[1])):
        print(hit.id, hit.distance)
