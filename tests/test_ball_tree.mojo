from std.collections import Array
from std.memory import bitcast
from std.testing import assert_equal, assert_true, assert_raises
from datastructures.ball_tree import (
    _distance,
    BallTree,
    Point,
    Hit,
    distance,
    _up,
    _down,
    _INF,
    _MAX_FINITE,
)
from ball_tree_oracle import scan, reference_distance


def same(actual: List[Hit], expected: List[Hit]) raises:
    assert_equal(len(actual), len(expected))
    for i in range(len(actual)):
        assert_equal(actual[i].id, expected[i].id)
        assert_equal(actual[i].distance, expected[i].distance)


def check_structure[
    D: Int, L: Int
](tree: BallTree[D, L], original: List[Point[D]]) raises:
    assert_equal(len(tree), len(original))
    if len(tree) == 0:
        assert_equal(len(tree._nodes), 0)
        return
    var owners = List[Int](fill=0, length=len(tree))
    var parents = List[Int](fill=0, length=len(tree._nodes))
    assert_equal(tree._nodes[0].begin, 0)
    assert_equal(tree._nodes[0].end, len(tree))
    for i in range(len(tree._nodes)):
        var node = tree._nodes[i].copy()
        assert_true(node.begin >= 0 and node.end <= len(tree))
        assert_true(node.begin < node.end)
        assert_true(node.radius >= 0)
        for p in range(node.begin, node.end):
            assert_true(
                reference_distance(node.center, tree._points[p]) <= node.radius
            )
        if node.left < 0:
            assert_equal(node.right, -1)
            assert_true(node.end - node.begin <= L)
            for p in range(node.begin, node.end):
                var id = tree._ids[p]
                assert_true(id >= 0 and id < len(tree))
                owners[id] += 1
                for d in range(D):
                    assert_equal(
                        tree._points[p].coords[d], original[id].coords[d]
                    )
        else:
            assert_true(node.end - node.begin > L)
            assert_true(node.left > i and node.right > i)
            assert_true(
                node.left < len(tree._nodes) and node.right < len(tree._nodes)
            )
            parents[node.left] += 1
            parents[node.right] += 1
            var a = tree._nodes[node.left].copy()
            var b = tree._nodes[node.right].copy()
            assert_equal(a.begin, node.begin)
            assert_equal(a.end, b.begin)
            assert_equal(b.end, node.end)
            assert_true(abs((a.end - a.begin) - (b.end - b.begin)) <= 1)
    for count in owners:
        assert_equal(count, 1)
    assert_equal(parents[0], 0)
    for i in range(1, len(parents)):
        assert_equal(parents[i], 1)
    assert_true(len(tree._nodes) <= 2 * len(tree) - 1)


def check_query[
    D: Int, L: Int
](
    tree: BallTree[D, L],
    points: List[Point[D]],
    query: Point[D],
    radius: Float64,
) raises:
    for k in [0, 1, 2, 7, len(points), len(points) + 9]:
        same(tree.knn(query, k), scan(points, query, k, _INF))
    same(
        tree.within_radius(query, radius),
        scan(points, query, len(points), radius),
    )
    if len(points) > 0:
        var expected = scan(points, query, 1, _INF)
        var actual = tree.nearest(query)
        assert_equal(actual.id, expected[0].id)
        assert_equal(actual.distance, expected[0].distance)
    # Audit the very inequality used to prune, for every descendant.
    for i in range(len(tree._nodes)):
        var lower = tree._lower(i, query)
        assert_true(lower >= 0)
        for p in range(tree._nodes[i].begin, tree._nodes[i].end):
            assert_true(lower <= reference_distance(query, tree._points[p]))


def random_int(mut state: UInt64) -> Int:
    state = state * UInt64(6364136223846793005) + UInt64(1442695040888963407)
    return Int((state >> 32) & UInt64(0x7FFFFFFF))


def exercise[D: Int, L: Int]() raises:
    var state = UInt64(9173 + D * 100 + L)
    for mode in range(7):
        for n in [0, 1, 2, 3, 16, 17, 65]:
            var points = List[Point[D]]()
            for i in range(n):
                var coords = Array[Float64, D](fill=0)
                for d in range(D):
                    var x = Float64(random_int(state) % 33 - 16)
                    if mode == 0:  # identical
                        x = 7
                    elif mode == 1:  # collinear, duplicate-rich
                        x = Float64(i // 3) if d == 0 else Float64(0)
                    elif mode == 2:  # two clusters and a remote outlier
                        x = x / 1024 + Float64((i % 2) * 1000)
                        if i == n - 1:
                            x = 1e100
                    elif mode == 3:  # subnormals
                        x *= bitcast[DType.float64](UInt64(1))
                    elif mode == 4:  # huge finite values and overflow
                        x = _MAX_FINITE if i % 2 == 0 else -_MAX_FINITE
                    elif mode == 5:  # powers across the binary64 exponent range
                        x = bitcast[DType.float64](
                            UInt64(random_int(state) % 2047) << 52
                        )
                        if i % 2:
                            x = -x
                    coords[d] = x
                points.append(Point[D](coords^))
            var tree = BallTree[D, L](points)
            check_structure(tree, points)
            var again = BallTree[D, L](points)
            assert_equal(len(tree._nodes), len(again._nodes))
            for i in range(n):
                assert_equal(tree._ids[i], again._ids[i])
            for i in range(len(tree._nodes)):
                assert_equal(tree._nodes[i].radius, again._nodes[i].radius)
                assert_equal(tree._nodes[i].left, again._nodes[i].left)
                assert_equal(tree._nodes[i].right, again._nodes[i].right)
                for d in range(D):
                    assert_equal(
                        tree._nodes[i].center.coords[d],
                        again._nodes[i].center.coords[d],
                    )
            for q in range(8):
                var coords = Array[Float64, D](fill=0)
                for d in range(D):
                    coords[d] = Float64(random_int(state) % 101 - 50) / 4
                var query = Point[D](coords^)
                if n > 0 and q % 2 == 0:
                    query = points[q % n].copy()
                var radius = Float64(q * 10)
                if n > 0 and q % 3 == 0:
                    radius = reference_distance(query, points[(q + 1) % n])
                    if radius == _INF:
                        radius = _MAX_FINITE
                check_query(tree, points, query, radius)
    print("passed dimension", D, "capacity", L)


def errors_and_ownership() raises:
    var points = List[Point[2]]()
    var empty = BallTree[2, 1](points)
    var zero = Point[2]([0.0, 0.0])
    with assert_raises():
        _ = empty.nearest(zero)
    with assert_raises():
        _ = empty.knn(zero, -1)
    with assert_raises():
        _ = empty.within_radius(zero, -1)
    for invalid in [
        _INF,
        -_INF,
        bitcast[DType.float64](UInt64(0x7FF8000000000000)),
    ]:
        var bad = Point[2]([invalid, 0.0])
        with assert_raises():
            _ = empty.knn(bad, 0)
        with assert_raises():
            _ = empty.nearest(bad)
        with assert_raises():
            _ = empty.within_radius(bad, 0)
        with assert_raises():
            _ = empty.within_radius(zero, invalid)
        points.append(bad^)
        with assert_raises():
            _ = BallTree[2](points)
        points.clear()
    points.append(Point[2]([3.0, 4.0]))
    points.append(Point[2]([-3.0, -4.0]))
    points.append(Point[2]([3.0, 4.0]))
    var tree = BallTree[2, 1](points)
    var copied = tree.copy()
    var moved = tree^
    var saved = copied.knn(zero, 3)
    points[0].coords[0] = 9000
    points.clear()
    assert_equal(copied.nearest(zero).id, 0)
    assert_equal(moved.nearest(zero).id, 0)
    # Destroy original containers while retaining a returned owned result.
    moved = BallTree[2, 1](points)
    copied = BallTree[2, 1](points)
    assert_equal(len(moved), 0)
    assert_equal(len(copied), 0)
    assert_equal(len(saved), 3)
    assert_equal(saved[0].id, 0)
    var ties = List[Point[2]]()
    ties.append(Point[2]([3.0, 4.0]))
    ties.append(Point[2]([-3.0, -4.0]))
    var tied_tree = BallTree[2, 1](ties)
    var boundary = distance(zero, ties[0])
    assert_true(boundary >= 5 and boundary < 5.00000000000002)
    assert_equal(len(tied_tree.within_radius(zero, boundary)), 2)
    assert_equal(len(tied_tree.within_radius(zero, _down(boundary))), 0)
    assert_equal(len(tied_tree.within_radius(zero, _up(boundary))), 2)
    assert_equal(tied_tree.nearest(zero).id, 0)
    assert_equal(distance(zero, zero), 0)
    var signed_zero = Point[2]([-0.0, 0.0])
    assert_equal(distance(zero, signed_zero), 0)
    assert_true(_distance[2, False](zero, ties[0]) <= 5)
    assert_equal(
        distance(Point[2]([_MAX_FINITE, 0.0]), Point[2]([-_MAX_FINITE, 0.0])),
        _INF,
    )
    assert_true(
        distance(zero, Point[2]([bitcast[DType.float64](UInt64(1)), 0.0])) > 0
    )
    # Explicitly prove a well-separated subtree has a useful, nonzero bound.
    var cluster = List[Point[2]]()
    for i in range(20):
        cluster.append(Point[2]([Float64(i * 100), 0.0]))
    var clustered = BallTree[2, 1](cluster)
    var positive = False
    for i in range(len(clustered._nodes)):
        positive = positive or clustered._lower(i, zero) > 100
    assert_true(positive)


def numerical_edges() raises:
    # Independent analytic 1D enclosure: the real distance to zero is |x|.
    var state = UInt64(2718281828)
    var zero = Point[1]([0.0])
    for _ in range(20000):
        _ = random_int(state)
        var bits = state & UInt64(0x7FFFFFFFFFFFFFFF)
        if bits >= UInt64(0x7FF0000000000000):
            continue
        var x = bitcast[DType.float64](bits)
        var p = Point[1]([x])
        assert_true(_distance[1, False](p, zero) <= x)
        assert_true(distance(p, zero) >= x)
        assert_true(distance(p, zero) > 0 or x == 0)
    # Adjacent representable coordinates, cancellation, and exponent mixtures.
    for _ in range(12):
        var points = List[Point[3]]()
        for _ in range(31):
            var coords = Array[Float64, 3](fill=0)
            for d in range(3):
                _ = random_int(state)
                var bits = state
                if (bits & UInt64(0x7FF0000000000000)) == UInt64(
                    0x7FF0000000000000
                ):
                    bits ^= UInt64(0x0010000000000000)
                coords[d] = bitcast[DType.float64](bits)
            points.append(Point[3](coords^))
        points.append(Point[3]([1.0, 1.0, 1.0]))
        points.append(Point[3]([_up(1.0), _down(1.0), 1.0]))
        var tree = BallTree[3, 2](points)
        check_structure(tree, points)
        for q in range(8):
            check_query(tree, points, points[q], _MAX_FINITE)
    # Failure after partially filling an owning snapshot and ID buffer.
    var invalid = List[Point[1]]()
    invalid.append(Point[1]([0.0]))
    invalid.append(Point[1]([_INF]))
    with assert_raises():
        _ = BallTree[1](invalid)
    # Larger identical input must still terminate with bounded leaf occupancy.
    var points = List[Point[1]]()
    for _ in range(4097):
        points.append(Point[1]([42.0]))
    var tree = BallTree[1, 3](points)
    check_structure(tree, points)
    var hits = tree.knn(zero, 7)
    for i in range(7):
        assert_equal(hits[i].id, i)
    print("passed analytic bounds, raw-bit fuzz, 4097 identical records")


def check_splits[
    D: Int, L: Int
](tree: BallTree[D, L], index: Int, depth: Int) raises:
    # Every (coordinate, ID) key on the left precedes every one on the right.
    var node = tree._nodes[index].copy()
    if node.left < 0:
        return
    var mid = tree._nodes[node.left].end
    var axis = depth % D
    var least = mid
    for i in range(mid, node.end):
        var x = tree._points[least].coords[axis]
        var y = tree._points[i].coords[axis]
        if y < x or (y == x and tree._ids[i] < tree._ids[least]):
            least = i
    var x = tree._points[least].coords[axis]
    for i in range(node.begin, mid):
        var y = tree._points[i].coords[axis]
        assert_true(y < x or (y == x and tree._ids[i] < tree._ids[least]))
    # That least key is the median, whose record is the center.
    for d in range(D):
        assert_equal(node.center.coords[d], tree._points[least].coords[d])
    check_splits(tree, node.right, depth + 1)
    check_splits(tree, node.left, depth + 1)


def larger_inputs[D: Int, L: Int]() raises:
    # Past the direct-insertion size of the median selection, with many ties,
    # sorted and reversed coordinates, and k on both sides of n.
    var state = UInt64(4242)
    for mode in range(4):
        for n in [100, 129, 700]:
            var points = List[Point[D]]()
            for i in range(n):
                var coords = Array[Float64, D](fill=0)
                for d in range(D):
                    if mode == 0:
                        coords[d] = Float64(random_int(state) % 5)
                    elif mode == 1:
                        coords[d] = Float64(i)
                    elif mode == 2:
                        coords[d] = Float64(n - i)
                    else:
                        coords[d] = Float64(random_int(state) % 100000)
                points.append(Point[D](coords^))
            var tree = BallTree[D, L](points)
            check_structure(tree, points)
            check_splits(tree, 0, 0)
            var query = points[n // 3].copy()
            check_query(tree, points, query, 3)
            for k in [n // 2, n - 1, n + 1]:
                same(tree.knn(query, k), scan(points, query, k, _INF))
    print("passed larger inputs, dimension", D, "capacity", L)


def main() raises:
    larger_inputs[1, 1]()
    larger_inputs[2, 16]()
    errors_and_ownership()
    numerical_edges()
    exercise[1, 1]()
    exercise[2, 1]()
    exercise[2, 3]()
    exercise[3, 16]()
    exercise[8, 4]()
    exercise[8, 128]()
    print(
        "PASS: invariants, ownership, errors, 2448 differential query bundles"
    )
