from std.testing import (
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
    TestSuite,
)
from datastructures import (
    RootedForest,
    BinaryLiftingLCA,
    HeavyLightDecomposition,
    HeavyLightTree,
    Monoid,
    IntSum,
    IntMin,
)


struct Concatenate(Monoid):
    comptime Value = String

    @staticmethod
    def identity() -> String:
        return String()

    @staticmethod
    def combine(left: String, right: String) -> String:
        return left + right


def model_path(parents: List[Int], u: Int, v: Int) -> List[Int]:
    var left = List[Int]()
    var right = List[Int]()
    var a = u
    var b = v
    while a != -1:
        left.append(a)
        a = parents[a]
    while b != -1:
        right.append(b)
        b = parents[b]
    if left[len(left) - 1] != right[len(right) - 1]:
        return List[Int]()
    var i = len(left) - 1
    var j = len(right) - 1
    while i >= 0 and j >= 0 and left[i] == right[j]:
        i -= 1
        j -= 1
    var result = List[Int]()
    for k in range(i + 2):
        result.append(left[k])
    for k in range(j, -1, -1):
        result.append(right[k])
    return result^


def check_forest(parents: List[Int]) raises:
    var forest = RootedForest(parents)
    var lca = BinaryLiftingLCA(parents)
    var hld = HeavyLightDecomposition(parents)
    var values = List[Int]()
    var words = List[String]()
    for v in range(len(parents)):
        values.append(v + 1)
        words.append(String(v) + ":")
    var sums = HeavyLightTree[IntSum](parents, values)
    var minimum = HeavyLightTree[IntMin](parents, values)
    var strings = HeavyLightTree[Concatenate](parents, words)
    for step in range(3):
        for u in range(len(parents)):
            assert_equal(forest.vertex_at(forest.position(u)), u)
            assert_equal(forest.parent(u), parents[u])
            var a = u
            var distance = 0
            while a != -1:
                assert_equal(lca.ancestor(u, distance).value(), a)
                a = parents[a]
                distance += 1
            assert_equal(forest.depth(u), distance - 1)
            assert_false(lca.ancestor(u, distance))
            var start, end = hld.subtree_range(u)
            var total = 0
            var text_value = String()
            for pos in range(start, end):
                text_value += words[forest.vertex_at(pos)]
            for v in range(len(parents)):
                a = v
                var descendant = False
                while a != -1:
                    if a == u:
                        descendant = True
                    a = parents[a]
                assert_equal(descendant, start <= forest.position(v) < end)
                if descendant:
                    total += values[v]
            assert_equal(sums.query_subtree(u), total)
            assert_equal(strings.query_subtree(u), text_value)
            for v in range(len(parents)):
                var path = model_path(parents, u, v)
                if len(path) == 0:
                    assert_false(lca.lca(u, v))
                    assert_false(hld.lca(u, v))
                    with assert_raises():
                        _ = hld.path_ranges(u, v)
                    with assert_raises():
                        _ = sums.query_path(u, v)
                    continue
                total = 0
                text_value = String()
                var smallest = IntMin.identity()
                var ancestor = path[0]
                for node in path:
                    total += values[node]
                    smallest = min(smallest, values[node])
                    text_value += words[node]
                    if forest.depth(node) < forest.depth(ancestor):
                        ancestor = node
                assert_equal(lca.lca(u, v).value(), ancestor)
                assert_equal(hld.lca(u, v).value(), ancestor)
                assert_equal(sums.query_path(u, v), total)
                assert_equal(minimum.query_path(u, v), smallest)
                assert_equal(strings.query_path(u, v), text_value)
                var emitted = List[Int]()
                var parts = hld.path_ranges(u, v)
                for part in parts:
                    if part.reverse:
                        for pos in range(part.end - 1, part.start - 1, -1):
                            emitted.append(forest.vertex_at(pos))
                    else:
                        for pos in range(part.start, part.end):
                            emitted.append(forest.vertex_at(pos))
                assert_equal(len(emitted), len(path))
                for i in range(len(path)):
                    assert_equal(emitted[i], path[i])
        for v in range(len(parents)):
            values[v] = step * 3 - v
            words[v] = "[" + String(step) + "/" + String(v) + "]"
            sums.set(v, values[v])
            minimum.set(v, values[v])
            strings.set(v, words[v])
            assert_equal(sums.get(v), values[v])


def test_models() raises:
    check_forest(List[Int]())
    check_forest([-1])
    check_forest([2, 2, -1, 0, -1, 4, 1])
    var state = UInt64(20261005)
    for shape in range(4):
        var parents = List[Int]()
        for v in range(40):
            state = state * 1664525 + 1013904223
            if v == 0 or (shape == 3 and v % 7 == 0):
                parents.append(-1)
            elif shape == 0:
                parents.append(v - 1)
            elif shape == 1:
                parents.append(0)
            else:
                parents.append(Int(state % UInt64(v)))
        check_forest(parents)


def test_invalid_and_copy() raises:
    var bad_inputs: List[List[Int]] = [
        [0],
        [1, 0],
        [-2],
        [1],
        [-1, 2, 1],
        [3, -1],
    ]
    for parents in bad_inputs:
        with assert_raises():
            _ = RootedForest(parents)
        with assert_raises():
            _ = BinaryLiftingLCA(parents)
        with assert_raises():
            _ = HeavyLightDecomposition(parents)
    var parents: List[Int] = [-1, 0, 0]
    var words: List[String] = ["a", "b", "c"]
    var tree = HeavyLightTree[Concatenate](parents, words)
    var copy = tree.copy()
    var forest = RootedForest(parents)
    var fc = forest.copy()
    var lca = BinaryLiftingLCA(parents)
    var lc = lca.copy()
    var hld = HeavyLightDecomposition(parents)
    var hc = hld.copy()
    parents[0] = 2
    words[0] = "changed"
    tree.set(0, "z")
    assert_equal(copy.query_path(1, 2), "bac")
    assert_equal(tree.query_path(1, 2), "bzc")
    assert_equal(fc.root(2), 0)
    assert_equal(lc.lca(1, 2).value(), 0)
    assert_equal(hc.forest().parent(2), 0)
    for v in [-1, 3]:
        with assert_raises():
            tree.set(v, "invalid")
        with assert_raises():
            _ = tree.get(v)
        with assert_raises():
            _ = tree.query_subtree(v)
        with assert_raises():
            _ = tree.query_path(0, v)
        with assert_raises():
            _ = lca.lca(v, 0)
        with assert_raises():
            _ = hld.lca(v, 0)
        with assert_raises():
            _ = hld.lca(0, v)
        with assert_raises():
            _ = lca.ancestor(v, 0)
        with assert_raises():
            _ = forest.vertex_at(v)
    with assert_raises():
        _ = lca.ancestor(0, -1)
    with assert_raises():
        _ = HeavyLightTree[Concatenate]([-1], List[String]())
    var empty = HeavyLightTree[IntSum](List[Int](), List[Int]())
    assert_equal(len(empty), 0)
    with assert_raises():
        _ = empty.query_path(0, 0)
    assert_equal(tree.query_path(1, 2), "bzc")


def test_deep_iterative_chain() raises:
    var parents = List[Int]()
    var values = List[Int]()
    for v in range(50000):
        parents.append(v - 1)
        values.append(1)
    var lca = BinaryLiftingLCA(parents)
    var tree = HeavyLightTree[IntSum](parents, values)
    assert_equal(lca.lca(123, 49999).value(), 123)
    assert_equal(lca.ancestor(49999, 49999).value(), 0)
    var hld = HeavyLightDecomposition(parents)
    assert_equal(hld.lca(123, 49999).value(), 123)
    assert_equal(hld.forest().depth(49999), 49999)
    assert_equal(tree.query_path(49999, 0), 50000)
    assert_equal(tree.query_subtree(123), 50000 - 123)


def test_sliced_forest_inputs_are_snapshotted() raises:
    var parents = [99, -1, 0, 0, 99]
    var values = [99, 5, 6, 7, 99]
    var hld = HeavyLightDecomposition(parents[1:4])
    var tree = HeavyLightTree[IntSum](parents[1:4], values[1:4])
    var snapshot = hld.forest().copy()
    parents[1] = 77
    values[2] = 88
    assert_equal(snapshot.parent(2), 0)
    assert_equal(tree.query_path(1, 2), 18)
    hld = HeavyLightDecomposition([])
    assert_equal(len(hld.forest()), 0)
    assert_equal(len(snapshot), 3)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
