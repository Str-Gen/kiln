from std.collections import Set
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import (
    UndirectedEdge,
    planarity,
    connected_components,
    is_planar_rotation,
    is_kuratowski_subdivision,
)

from datastructures._kuratowski import (
    _SearchTree,
    _bounded_obstruction,
    _critical_child,
    _kernel,
)
from datastructures._left_right import _Orientation, _simple_planar

comptime E = UndirectedEdge
comptime SAMPLES = 20000


def _check_order(n: Int, edges: List[E], rows: List[List[Int]]) raises:
    # Traverse the mirror rotation. Components each have their own sphere.
    assert_equal(len(rows), n)
    var seen = Set[Int]()
    var previous = List[Int](length=2 * len(edges), fill=-1)
    var faces = 0
    for v in range(n):
        var k = len(rows[v])
        faces += Int(k == 0)
        for i in range(k):
            var d = rows[v][i]
            assert_true(0 <= d < 2 * len(edges))
            assert_equal(edges[d // 2].u if d % 2 == 0 else edges[d // 2].v, v)
            seen.add(d)
            previous[d] = rows[v][(i + k - 1) % k]
    assert_equal(len(seen), 2 * len(edges))
    for start in range(2 * len(edges)):
        if start not in seen:
            continue
        faces += 1
        var d = start
        while d in seen:
            seen.remove(d)
            d = previous[d ^ 1]
        assert_equal(d, start)
    var labels = connected_components(n, edges)
    var count = 0
    for label in labels:
        count = max(count, label + 1)
    assert_equal(n - len(edges) + faces, 2 * count)


def _small_forbidden(n: Int, edges: List[E]) -> Bool:
    # With at most six vertices only K5 can have a subdivided edge.
    if n < 5 or len(edges) < 9:
        return False
    var rows = List[Int](length=6, fill=0)
    for e in edges:
        rows[e.u] |= 1 << e.v
        rows[e.v] |= 1 << e.u
    for skip in range(6):
        var missing = 0
        for i in range(6):
            if i == skip:
                continue
            for j in range(i):
                if j == skip or rows[i] & (1 << j):
                    continue
                missing += 1
                if not rows[skip] & (1 << i) or not rows[skip] & (1 << j):
                    missing += 1
        if missing <= 1:
            return True
    if n == 6:
        for i in range(1, 6):
            for j in range(1, i):
                var others = 63 ^ (1 | (1 << i) | (1 << j))
                if (rows[0] & rows[i] & rows[j] & others) == others:
                    return True
    return False


def _check(n: Int, edges: List[E], expected: Bool) raises:
    var answer = planarity(n, edges)
    assert_equal(answer.is_planar, expected)
    if expected:
        assert_equal(len(answer.obstruction), 0)
        _check_order(n, edges, answer.rotation)
        assert_true(is_planar_rotation(n, edges, answer.rotation))
    else:
        assert_equal(len(answer.rotation), 0)
        assert_true(is_kuratowski_subdivision(n, edges, answer.obstruction))
        if n <= 6:
            var selected = List[E]()
            for i in answer.obstruction:
                selected.append(edges[i].copy())
            assert_true(_small_forbidden(n, selected))
            for j in range(len(selected)):
                var reduced = selected.copy()
                _ = reduced.pop(j)
                assert_false(_small_forbidden(n, reduced))


def test_all_simple_graphs_through_six() raises:
    for n in range(7):
        for mask in range(1 << (n * (n - 1) // 2)):
            var edges = List[E]()
            var i = 0
            for u in range(n):
                for v in range(u):
                    if mask & (1 << i):
                        edges.append(E(u, v))
                    i += 1
            _check(n, edges, not _small_forbidden(n, edges))


def test_triangulations_parallel_edges_and_loops() raises:
    var s = UInt64(4701)
    for i in range(96):
        var edges: List[E] = [E(0, 1), E(1, 2), E(2, 0)]
        var faces: List[Tuple[Int, Int, Int]] = [(0, 1, 2), (2, 1, 0)]
        for v in range(3, 3 + i):
            s = s * 6364136223846793005 + 1442695040888963407
            var t = faces.pop(Int(s >> 32) % len(faces))
            var a = t[0]
            var b = t[1]
            var c = t[2]
            faces.append((a, b, v))
            faces.append((b, c, v))
            faces.append((c, a, v))
            edges.append(E(v, a))
            edges.append(E(b, v))
            edges.append(E(c, v))
        for j in range(len(edges) - 1, 0, -1):
            s = s * 6364136223846793005 + 1442695040888963407
            edges.swap_elements(j, Int(s >> 32) % (j + 1))
        _check(i + 3, edges, True)
        for j in range(len(edges)):
            var u = edges[j].u
            var v = edges[j].v
            edges.append(E(v, u))
            edges.append(E(u, v))
            edges.append(E(v, v))
        edges.append(E(i + 4, i + 5))
        edges.append(E(i + 4, i + 4))
        _check(i + 6, edges, True)


def _subdivision(size: Int, scale: Int) raises:
    var n = size
    var edges = List[E]()
    for i in range(size):
        for j in range(i):
            if size == 6 and (j >= 3 or i < 3):
                continue
            var v = j
            for _ in range(scale):
                edges.append(E(n, v))
                v = n
                n += 1
            edges.append(E(v, i))
    var needed = len(edges)
    for i in range(11):
        edges.append(E(i % size, n))
        n += 1
    edges.append(E(0, 0))
    var got = planarity(n, edges)
    assert_false(got.is_planar)
    assert_equal(len(got.obstruction), needed)
    var ids = got.obstruction.copy()
    sort(ids)
    for i in range(needed):
        assert_equal(ids[i], i)
    assert_true(is_kuratowski_subdivision(n, edges, ids))
    ids.append(needed)
    assert_false(is_kuratowski_subdivision(n, edges, ids))
    _ = edges.pop(needed - 1)
    _check(n, edges, True)


def test_long_subdivisions_and_iterative_traversal() raises:
    for n in [5, 6]:
        for scale in [0, 1, 9, 4096]:
            _subdivision(n, scale)
    var long = List[E]()
    for i in range(65536):
        long.append(E(i, i + 1))
    long.append(E(65536, 0))
    _check(65537, long, True)


def test_invalid_graphs_and_certificates() raises:
    var edges: List[E] = [E(0, 0), E(0, 0)]
    assert_true(is_planar_rotation(1, edges, [[0, 1, 2, 3]]))
    assert_false(is_planar_rotation(1, edges, [[0, 2, 1, 3]]))
    assert_false(is_planar_rotation(1, edges, [[0, 1, 1, 3]]))
    assert_false(is_planar_rotation(1, edges, [[0, 1, 3]]))
    assert_false(is_planar_rotation(1, edges, [[0, 1, 2, Int.max]]))
    assert_false(is_planar_rotation(1, edges, []))
    assert_false(is_planar_rotation(2, [E(0, 1)], [[1], [0]]))
    assert_false(is_kuratowski_subdivision(1, edges, [0, 0]))
    assert_false(is_kuratowski_subdivision(1, edges, [Int.min]))
    assert_false(is_kuratowski_subdivision(1, edges, [Int.max]))
    for n in [Int.min, -1, Int.max]:
        with assert_raises():
            _ = planarity(n, [])
    for v in [-1, 1, Int.max]:
        with assert_raises():
            _ = planarity(1, [E(0, v)])
        with assert_raises():
            _ = is_planar_rotation(1, [E(v, 0)], [])
        with assert_raises():
            _ = is_kuratowski_subdivision(1, [E(0, v)], [])


def _suppress(n: Int, edges: List[E], ids: List[Int]) raises:
    # Independent verifier for small witnesses. Suppress one vertex at
    # a time in a dense bit matrix and disallow duplicate edges.
    var rows = List[Int](length=n, fill=0)
    for i in ids:
        assert_true(0 <= i < len(edges))
        var a = edges[i].u
        var b = edges[i].v
        assert_true(a != b and not (rows[a] & (1 << b)))
        rows[a] |= 1 << b
        rows[b] |= 1 << a
    var names = List[Int](length=n, fill=-1)
    var count = 0
    for v in range(n):
        var adjacent = List[Int]()
        for u in range(n):
            if rows[v] & (1 << u):
                adjacent.append(u)
        if len(adjacent) == 2:
            var a = adjacent[0]
            var b = adjacent[1]
            assert_false(Bool(rows[a] & (1 << b)))
            rows[a] ^= (1 << b) | (1 << v)
            rows[b] ^= (1 << a) | (1 << v)
            rows[v] = 0
        elif len(adjacent):
            names[v] = count
            count += 1
    assert_true(count == 5 or count == 6)
    var residual = List[E]()
    for u in range(n):
        for v in range(u):
            if rows[u] & (1 << v):
                residual.append(E(names[u], names[v]))
    assert_equal(len(residual), 15 - count)
    assert_true(_small_forbidden(count, residual))


def test_random_sparse_multigraphs_and_relabelings() raises:
    var s = UInt64(4702)
    var negative = 0
    var positive = 0
    for sample in range(1536):
        var n = 7 + sample % 26
        var edges = List[E]()
        var reverse = List[E]()
        for _ in range((sample // 2) % (4 * n)):
            s = s * 6364136223846793005 + 1442695040888963407
            var u = Int(s >> 32) % n
            var v = Int(s >> 16) % n
            edges.append(E(u, v))
        for j in range(len(edges) - 1, -1, -1):
            reverse.append(E(n - 1 - edges[j].v, n - 1 - edges[j].u))
        var r = planarity(n, edges)
        if r.is_planar:
            _check_order(n, edges, r.rotation)
            positive += 1
        else:
            _suppress(n, edges, r.obstruction)
            negative += 1
        var other = planarity(n, reverse)
        assert_equal(r.is_planar, other.is_planar)
        if other.is_planar:
            _check_order(n, reverse, other.rotation)
        else:
            _suppress(n, reverse, other.obstruction)
    assert_true(positive > 300 and negative > 300)


def _next(mut s: UInt64) -> Int:
    s = s * 6364136223846793005 + 1442695040888963407
    return Int(s >> 33)


def _simplified(n: Int, edges: List[E]) -> List[E]:
    var seen = Set[Int]()
    var simple = List[E]()
    for e in edges:
        var key = min(e.u, e.v) * n + max(e.u, e.v)
        if e.u != e.v and key not in seen:
            seen.add(key)
            simple.append(e.copy())
    return simple^


def _compare_solvers(n: Int, edges: List[E]) raises -> Bool:
    # Edge addition and the left-right test must agree on the verdict. Its
    # partial obstruction must reduce to at most fifteen paths.
    var simple = _simplified(n, edges)
    var expected = _simple_planar(n, simple)
    var g = _Orientation(n, simple)
    assert_equal(Bool(_critical_child(_SearchTree(g), g)), not expected)
    if not expected:
        var kernel = _kernel(n, simple, _bounded_obstruction(simple, g))
        assert_false(_simple_planar(kernel[0], kernel[1]))
        assert_true(len(kernel[1]) <= 15)
    _check(n, edges, expected)
    return expected


def _shuffled(n: Int, edges: List[E], mut s: UInt64) -> List[E]:
    var names = [i for i in range(n)]
    for i in range(n - 1, 0, -1):
        names.swap_elements(i, _next(s) % (i + 1))
    var result = List[E]()
    for e in edges:
        if _next(s) % 2:
            result.append(E(names[e.u], names[e.v]))
        else:
            result.append(E(names[e.v], names[e.u]))
    for i in range(len(result) - 1, 0, -1):
        result.swap_elements(i, _next(s) % (i + 1))
    return result^


def test_verdicts_on_seven_and_eight_vertices() raises:
    var s = UInt64(4703)
    var counts = [0, 0]
    for sample in range(SAMPLES):
        var n = 7 + sample % 2
        var edges = List[E]()
        var weight = 4 + (sample // 2) % 5
        for u in range(n):
            for v in range(u):
                if _next(s) % 10 < weight:
                    edges.append(E(u, v))
        counts[Int(_compare_solvers(n, edges))] += 1
    assert_true(min(counts[0], counts[1]) > SAMPLES // 20)


def _add_triangulation(
    mut n: Int, mut edges: List[E], size: Int, mut s: UInt64
):
    # Glue a stacked triangulation to an existing vertex.
    var faces: List[Tuple[Int, Int, Int]] = [(_next(s) % n, n, n + 1)]
    edges.append(E(faces[0][0], n))
    edges.append(E(n, n + 1))
    edges.append(E(n + 1, faces[0][0]))
    n += 2
    for _ in range(size):
        var a, b, c = faces.pop(_next(s) % len(faces))
        for corner in [a, b, c]:
            edges.append(E(corner, n))
        faces.append((a, b, n))
        faces.append((b, c, n))
        faces.append((c, a, n))
        n += 1


def _add_clutter(mut n: Int, mut edges: List[E], mut s: UInt64):
    # Everything here keeps planarity.
    for _ in range(_next(s) % 5):
        _add_triangulation(n, edges, _next(s) % 9, s)
    for _ in range(_next(s) % 9):
        edges.append(E(_next(s) % n, n))
        n += 1
    for _ in range(_next(s) % 9):
        # Replace an edge by a path, or add an ear or a parallel edge to it.
        var i = _next(s) % len(edges)
        var e = edges[i].copy()
        var kind = _next(s) % 3
        if kind == 0:
            edges.append(E(e.v, e.u))
            continue
        edges.append(E(e.u, n))
        edges.append(E(n, e.v))
        if kind == 1:
            _ = edges.pop(i)
        n += 1
    for _ in range(_next(s) % 3):
        var v = _next(s) % n
        edges.append(E(v, v))
    if _next(s) % 2:
        # A planar component of its own, and isolated vertices.
        var m = 1
        var other = List[E]()
        _add_triangulation(m, other, 5, s)
        for e in other:
            edges.append(E(e.u + n, e.v + n))
        n += m + _next(s) % 3


def test_forbidden_subdivisions_in_planar_clutter() raises:
    var s = UInt64(4704)
    for sample in range(SAMPLES // 5):
        var size = 5 + sample % 2
        var n = size
        var edges = List[E]()
        var stretch = 1 + (sample // 2) % 6
        for i in range(size):
            for j in range(i):
                if size == 6 and (j >= 3 or i < 3):
                    continue
                var v = j
                for _ in range(_next(s) % stretch):
                    edges.append(E(v, n))
                    v = n
                    n += 1
                edges.append(E(v, i))
        _add_clutter(n, edges, s)
        assert_false(_compare_solvers(n, _shuffled(n, edges, s)))


def test_chains_of_blocks_closed_by_few_edges() raises:
    # Planar parts joined at cut vertices, then one to four extra edges.
    # The cut vertices lie between the ends of the extra edges.
    var s = UInt64(4705)
    var counts = [0, 0]
    for sample in range(SAMPLES // 2):
        var n = 1
        var edges = List[E]()
        for _ in range(1 + _next(s) % 5):
            _add_triangulation(n, edges, _next(s) % 4, s)
        if sample % 2:
            # Sparse parts leave more freedom, and more critical shapes.
            for _ in range(len(edges) // 3):
                _ = edges.pop(_next(s) % len(edges))
        for _ in range(1 + _next(s) % 4):
            edges.append(E(_next(s) % n, _next(s) % n))
        # Two components in one graph.
        if sample % 7 == 0:
            for i in range(len(edges)):
                edges.append(E(edges[i].u + n, edges[i].v + n))
            n *= 2
        counts[Int(_compare_solvers(n, _shuffled(n, edges, s)))] += 1
    assert_true(min(counts[0], counts[1]) > SAMPLES // 40)


def test_moebius_ladders() raises:
    var s = UInt64(4706)
    for half in [3, 4, 5, 6, 7, 16, 33, 100, 8192]:
        var n = 2 * half
        var edges = List[E]()
        for i in range(n):
            edges.append(E(i, (i + 1) % n))
        for i in range(half):
            edges.append(E(i, i + half))
        assert_false(_compare_solvers(n, edges))
        assert_false(_compare_solvers(n, _shuffled(n, edges, s)))
        # Untwist the rails to obtain a planar prism.
        edges[half - 1] = E(half - 1, 0)
        edges[n - 1] = E(n - 1, half)
        assert_true(_compare_solvers(n, _shuffled(n, edges, s)))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
