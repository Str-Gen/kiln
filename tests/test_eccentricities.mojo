from std.testing import TestSuite, assert_equal, assert_true
from datastructures import SimpleUndirectedGraph, UndirectedEdge, eccentricities


def _make(n: Int, mask: Int) raises -> SimpleUndirectedGraph:
    var edges = List[UndirectedEdge]()
    var bit = 1
    for i in range(n):
        for j in range(i):
            if mask & bit:
                edges.append(UndirectedEdge(i, j))
                edges.append(UndirectedEdge(j, i))
            bit <<= 1
    return SimpleUndirectedGraph(n, edges)


def _close(mut dist: List[Int], n: Int):
    for k in range(n):
        for i in range(n):
            for j in range(n):
                dist[i * n + j] = min(
                    dist[i * n + j], dist[i * n + k] + dist[k * n + j]
                )


def _matrix(g: SimpleUndirectedGraph) raises -> List[Int]:
    var n = g.vertex_count()
    var dist = List[Int](length=n * n, fill=n + 1)
    for i in range(n):
        dist[i * n + i] = 0
        for j in g.neighbors(i):
            dist[i * n + j] = 1
    _close(dist, n)
    return dist^


def _check(g: SimpleUndirectedGraph) raises:
    var n = g.vertex_count()
    var d = _matrix(g)
    var r = eccentricities(g)
    var parts = 0
    var e = List[Int](length=n, fill=0)
    for i in range(n):
        var last = i
        for j in range(n):
            if d[i * n + j] < n and d[i * n + j] > e[i]:
                last = j
                e[i] = d[i * n + j]
        assert_equal(r.farthest[i], last)
    assert_equal(r.distances, e)
    for i in range(n):
        var first = i
        var radius = n
        var diameter = 0
        for j in range(n):
            if d[i * n + j] < n:
                first = min(first, j)
                radius = min(radius, e[j])
                diameter = max(diameter, e[j])
        if first < i:
            assert_equal(r.labels[i], r.labels[first])
            continue
        assert_equal(r.labels[i], parts)
        ref c = r.components[parts]
        assert_equal(c.radius, radius)
        assert_equal(c.diameter, diameter)
        var centers = List[Int]()
        for j in range(n):
            if d[i * n + j] < n and e[j] == radius:
                centers.append(j)
        assert_equal(c.centers, centers)
        parts += 1
    assert_equal(len(r.components), parts)


def test_all_masks() raises:
    for n in range(6):
        for mask in range(1 << (n * (n - 1) // 2)):
            _check(_make(n, mask))


def test_interleaved_and_even_path() raises:
    var edges = List[UndirectedEdge]()
    for i in range(31):
        edges.append(UndirectedEdge(2 * i + 2, 2 * i))
    for i in range(1, 16):
        edges.append(UndirectedEdge(2 * i + 1, 1))
    _check(SimpleUndirectedGraph(64, edges))


def test_many_singletons() raises:
    var r = eccentricities(SimpleUndirectedGraph(32769, []))
    assert_equal(len(r.components), 32769)
    for i in range(32769):
        assert_equal(r.labels[i], i)
        assert_equal(r.farthest[i], i)
        assert_equal(r.distances[i], 0)
        assert_equal(r.components[i].centers[0], i)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
