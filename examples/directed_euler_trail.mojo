from datastructures import directed_euler_trail


def main() raises:
    var edges: List[Tuple[Int, Int]] = [(0, 1), (0, 0), (1, 0), (0, 1)]
    var trail = directed_euler_trail(2, edges)
    if trail:
        print(trail.value().vertices, trail.value().edge_ids)
