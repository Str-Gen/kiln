"""Physical record order, original arc identity and invalid permutations."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    EdgePropertyMap,
    ReadablePropertyMap,
    WritablePropertyMap,
    AdjacencyListGraph,
    filtered_graph,
)


def _replace[
    M: WritablePropertyMap, //
](mut m: M, key: M.Key, var v: M.Value) raises -> M.Value:
    var before = m.get(key)
    m.put(key, v^)
    return before.take()


def _read[M: ReadablePropertyMap, //](m: M, key: M.Key) raises -> M.Value:
    var value = m.get(key)
    return value.take()


def _permutations(mut ids: List[Int], start: Int) raises:
    if start < len(ids):
        for i in range(start, len(ids)):
            ids.swap_elements(start, i)
            _permutations(ids, start + 1)
            ids.swap_elements(start, i)
        return
    var ref_values = List[Int]()
    var by_id = Dict[Int, Int]()
    for i in range(len(ids)):
        ref_values.append(19 * i - ids[i])
        by_id[ids[i]] = ref_values[i]
    var m = EdgePropertyMap[Int](ids, ref_values.copy())
    assert_equal(len(m), len(ids))
    for k in range(2 * len(ids)):
        var id = k % len(ids)
        var j = 0
        while ids[j] != id:
            j += 1
        assert_equal(m.slot(id), j)
        assert_equal(_read(m, id), by_id[id])
        assert_equal(_replace(m, id, -k), ref_values[j])
        by_id[id] = -k
        ref_values[j] = -k
        assert_equal(m.at(id), -k)
    for i in range(len(ids)):
        assert_equal(m.values()[i], ref_values[i])


def test_exhaustive_bijections() raises:
    var ids = List[Int]()
    for n in range(8):
        _permutations(ids, 0)
        ids.append(n)


def test_filtered_parallel_arcs() raises:
    var g = AdjacencyListGraph(3)
    g.add_edge(0, 2)
    g.add_edge(0, 2)
    g.add_edge(1, 1)
    g.add_edge(1, 2)
    var csr = g.to_csr()
    var mask: List[Bool] = [True, True, True, False]
    var view = filtered_graph(csr, mask)
    var m = EdgePropertyMap[String]([3, 1, 0, 2], ["no", "b", "a", "loop"])
    var saved = m.copy()
    var out = List[String]()
    for u in range(3):
        for edge in view.edges(u):
            out.append(m.at(edge.edge_id).copy())
            m.at(edge.edge_id) = "seen"
    assert_equal(out, ["a", "b", "loop"])
    assert_equal(saved.at(0), String("a"))
    assert_equal(m.at(3), String("no"))
    m.values()[1] = "edited"
    assert_equal(m.at(1), String("edited"))
    assert_equal(m.at(0), String("seen"))


def test_bad_keys() raises:
    with assert_raises():
        _ = EdgePropertyMap[Int]([0, 0], [1, 2])
    with assert_raises():
        _ = EdgePropertyMap[Int]([-1], [1])
    with assert_raises():
        _ = EdgePropertyMap[Int]([1], [1])
    with assert_raises():
        _ = EdgePropertyMap[Int]([0], [])
    var m = EdgePropertyMap[Int]([0], [7])
    var z = EdgePropertyMap[Int]([], [])
    assert_equal(len(z.values()), 0)
    with assert_raises():
        _ = z.get(0)
    var invalid = [Int.min, -1, 1, Int.max]
    for bad in invalid:
        with assert_raises():
            _ = m.get(bad)
        with assert_raises():
            m.put(bad, 9)
        with assert_raises():
            _ = m.at(bad)
    assert_equal(m.at(0), 7)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
