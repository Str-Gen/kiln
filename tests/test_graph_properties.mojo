"""Ordered dense and sparse property reads with distinct parallel arcs."""

from std.collections import ImmSpan
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    CSRGraph,
    DenseVertexMap,
    EdgePropertyMap,
    ReadablePropertyMap,
    ReadableVertexMap,
    SparseVertexMap,
    gather_vertex_properties,
    induced_graph,
    keyed_properties,
    reachable_graph,
)


def test_dense_widths_and_tails() raises:
    for n in range(66):
        var order = List[Int]()
        var arcs = List[Tuple[Int, Int]]()
        var values: List[Int] = [-1]
        var expected = List[Int]()
        for i in range(n):
            values.append(i * 19)
            order.append(n - i - 1)
            expected.append((n - i - 1) * 19)
            arcs.append((i, i))
        var view = ImmSpan(values)[1:]
        var result = induced_graph(CSRGraph(n, arcs), order)
        var v = DenseVertexMap[Int](List[Int](view))
        comptime for p in range(5):
            comptime width = 1 << p
            assert_equal(result.vertex_properties[width](view), expected)
            assert_equal(result.edge_properties[width](view), expected)
            assert_equal(gather_vertex_properties[width](v, order), expected)
        assert_equal(values[0], -1)


def test_sparse_and_permuted() raises:
    var g = CSRGraph(5, [(0, 2), (2, 0), (2, 3), (2, 0), (3, 3)])
    var result = reachable_graph(g, 2)
    var names = SparseVertexMap[String](5)
    names.put(2, "A")
    names.put(3, "B")
    var data: Dict[Int, Int] = {0: 7, 1: 11, 3: 13}
    var v, e = result.read_properties(names, keyed_properties(data))
    var wanted: List[Optional[String]] = [String("A"), None, String("B")]
    var costs: List[Optional[Int]] = [11, None, 13, 7, None]
    assert_equal(v, wanted)
    assert_equal(e, costs)
    names.put(2, "changed")
    data[0] = 100
    assert_equal(v, wanted)
    assert_equal(e, costs)
    var weights = EdgePropertyMap[Int]([3, 1, 4, 0, 2], [13, 11, 17, 7, 9])
    var _, assigned = result.read_properties(names, weights)
    var full: List[Optional[Int]] = [11, 9, 13, 7, 17]
    assert_equal(assigned, full)
    var original: List[String] = ["red", "blue", "gold", "grey", "pink"]
    var copied = result.edge_properties[8](original)
    original.clear()
    assert_equal(copied, ["blue", "gold", "grey", "red", "pink"])


@fieldwise_init
struct Events(ReadablePropertyMap, ReadableVertexMap):
    comptime Value = Int
    comptime Key = Int
    var events: ArcPointer[List[Int]]
    var offset: Int
    var stop: Int

    def __len__(self) -> Int:
        return 3

    def get(self, key: Int) raises -> Optional[Int]:
        self.events[].append(key + self.offset)
        if key == self.stop:
            raise Error("lookup failed")
        return key + self.offset


def test_errors_and_call_order() raises:
    var g = CSRGraph(3, [(2, 0), (0, 0), (1, 0), (2, 1)])
    var result = induced_graph(g, [2, 0])
    var log = ArcPointer(List[Int]())
    var v = Events(log, 0, -1)
    var e = Events(log, 10, 0)
    with assert_raises(contains="lookup failed"):
        _ = result.read_properties(v, e)
    assert_equal(log[], [2, 0, 12, 10])
    log[].clear()
    var wrong = DenseVertexMap[Int](2, fill=5)
    with assert_raises():
        _ = result.read_properties(wrong, e)
    var empty = induced_graph(g, List[Int]())
    var vs, es = empty.read_properties(v, e)
    assert_equal(len(vs) + len(es) + len(log[]), 0)
    with assert_raises():
        _ = empty.vertex_properties([1, 2])
    with assert_raises():
        _ = empty.edge_properties([1, 2, 3, 4, 5])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
