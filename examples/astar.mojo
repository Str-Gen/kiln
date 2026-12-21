"""Cross a four-neighbor grid with a captured Manhattan heuristic."""

from datastructures import WeightedEdge, astar


def main() raises:
    var columns = 5
    var cells = 4 * columns
    var goal = cells - 1
    var edges = List[WeightedEdge]()
    for u in range(cells):
        if u % columns + 1 < columns:
            edges.append(WeightedEdge(u, u + 1, 1))
            edges.append(WeightedEdge(u + 1, u, 1))
        if u + columns < cells:
            edges.append(WeightedEdge(u, u + columns, 1))
            edges.append(WeightedEdge(u + columns, u, 1))

    def manhattan(v: Int) {imm columns, imm goal} -> Int64:
        return Int64(
            abs(v // columns - goal // columns)
            + abs(v % columns - goal % columns)
        )

    var route = astar(cells, edges, 0, goal, manhattan)
    if case .some(distance) = route.distance:
        print("distance", distance, "settled", route.settled)
        for v in route.vertices:
            print(v // columns, v % columns)
    else:
        print("unreachable")
