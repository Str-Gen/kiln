from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import EulerLCA, BinaryLiftingLCA
from datastructures.euler_lca import _LinearMinimum


def _check(p: List[Int]) raises:
    var tree = EulerLCA(Span(p))
    var jumps = BinaryLiftingLCA(p)
    var n = len(p)
    assert_equal(len(tree), n)
    var roots = 0
    for i in range(n):
        roots += Int(p[i] < 0)
        var a = i
        var distance = List[Int](length=n, fill=-1)
        var depth = 0
        while a != -1:
            distance[a] = depth
            depth += 1
            a = p[a]
        assert_equal(tree.depth(i), depth - 1)
        for j in range(n):
            var b = j
            var d = 0
            while b != -1 and distance[b] < 0:
                b = p[b]
                d += 1
            var got = tree.lca(i, j)
            var lifted = jumps.lca(i, j)
            var dist = tree.distance(i, j)
            assert_equal(Bool(got), b >= 0)
            assert_equal(Bool(lifted), b >= 0)
            assert_equal(Bool(dist), b >= 0)
            if b >= 0:
                assert_equal(got.value(), b)
                assert_equal(lifted.value(), b)
                assert_equal(dist.value(), d + distance[b])
    assert_equal(len(tree._rmq), 2 * n - roots)


def test_all_index_ordered_forests_and_reversals() raises:
    var count = 1
    for n in range(8):
        if n:
            count *= n
        for code in range(count):
            var p = List[Int]()
            var rev = List[Int](length=n, fill=-1)
            var x = code
            for i in range(n):
                var parent = x % (i + 1) - 1
                x //= i + 1
                p.append(parent)
                if parent >= 0:
                    rev[n - 1 - i] = n - 1 - parent
            _check(p)
            _check(rev)


def test_long_path_and_snapshot() raises:
    var p = List[Int](length=65537, fill_with=lambda i: i - 1)
    var a = EulerLCA(p)
    p.clear()
    var b = a.copy()
    _ = a^
    for i in range(65537):
        assert_equal(b.lca(i, 65536).value(), i)
        assert_equal(b.distance(65536, i).value(), 65536 - i)


def test_multiroot_and_invalid() raises:
    _check([4, 3, -1, 4, 2, 0, -1, 6, 7, 2])
    with assert_raises():
        _ = EulerLCA([1, 0])
    with assert_raises():
        _ = EulerLCA([0])
    with assert_raises():
        _ = EulerLCA([-2])
    var a = EulerLCA([-1, -1])
    assert_false(Bool(a.lca(0, 1)))
    for i in [Int.min, -1, 2, Int.max]:
        with assert_raises():
            _ = a.lca(0, i)
        with assert_raises():
            _ = a.distance(i, 1)
        with assert_raises():
            _ = a.depth(i)


def test_block_minima_against_scans() raises:
    var state = UInt64(97)
    for n in [0, 1, 2, 63, 64, 65, 127, 128, 129, 200, 321]:
        for shape in range(4):
            var values = List[Int]()
            for i in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                if shape == 0:
                    values.append(i)
                elif shape == 1:
                    values.append(-i)
                else:
                    var spread = 3 if shape == 2 else 1000
                    values.append(Int((state >> 33) % UInt64(spread)))
            var index = _LinearMinimum(values.copy())
            assert_equal(len(index), n)
            for start in range(n):
                var least = values[start]
                for last in range(start, n):
                    least = min(least, values[last])
                    assert_equal(index.query(start, last), least)


def test_random_forests_across_blocks() raises:
    var state = UInt64(5)
    for n in [30, 33, 100, 180]:
        for window in [1, 4, 200]:
            var p = List[Int]()
            for i in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                var back = Int((state >> 33) % UInt64(min(i + 1, window)))
                p.append(-1 if i % 71 == 0 else i - 1 - min(back, i - 1))
            _check(p)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
