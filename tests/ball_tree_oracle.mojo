"""Independent exhaustive oracle: no tree traversal, bounds, or result helpers."""
from std.collections import Array
from std.math import sqrt
from std.memory import bitcast
from datastructures.ball_tree import Point, Hit


def next_up(x: Float64) -> Float64:
    var bits = bitcast[DType.uint64](x)
    if bits < UInt64(0x7FF0000000000000):
        bits += 1
    return bitcast[DType.float64](bits)


def reference_distance[D: Int](a: Point[D], b: Point[D]) -> Float64:
    var differences = Array[Float64, D](fill=0)
    var largest = Float64(0)
    for j in range(D):
        if a.coords[j] != b.coords[j]:
            differences[j] = next_up(abs(a.coords[j] - b.coords[j]))
        if differences[j] > largest:
            largest = differences[j]
    if largest == 0 or bitcast[DType.uint64](largest) == UInt64(
        0x7FF0000000000000
    ):
        return largest
    var accumulator = Float64(0)
    for j in range(D):
        if differences[j] != 0:
            var normalized = next_up(differences[j] / largest)
            var squared = next_up(normalized * normalized)
            accumulator = next_up(accumulator + squared)
    var root = next_up(sqrt(accumulator))
    return next_up(largest * root)


def scan[
    D: Int
](points: List[Point[D]], query: Point[D], k: Int, radius: Float64) -> List[
    Hit
]:
    var pending = List[Hit]()
    for i in range(len(points)):
        var d = reference_distance(query, points[i])
        if d <= radius:
            pending.append(Hit(i, d))
    # Selection sort deliberately independent of the tree's bounded insertion.
    for i in range(len(pending)):
        var best = i
        for j in range(i + 1, len(pending)):
            if pending[j].distance < pending[best].distance or (
                pending[j].distance == pending[best].distance
                and pending[j].id < pending[best].id
            ):
                best = j
        var tmp = pending[i]
        pending[i] = pending[best]
        pending[best] = tmp
    var result = List[Hit]()
    for i in range(min(k, len(pending))):
        result.append(pending[i])
    return result^
