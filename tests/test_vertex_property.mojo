"""Graph-independent property overlays, sparse holes and batched indexing."""
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    DenseVertexMap,
    SparseVertexMap,
    ReadableVertexMap,
    WritableVertexMap,
    gather_vertex_properties,
    scatter_vertex_properties,
)


def test_same_graph_two_maps() raises:
    comptime E = UndirectedEdge
    var g = SimpleUndirectedGraph(6, [E(1, 2), E(3, 1), E(1, 2)])
    var names = SparseVertexMap[String, 16](g.vertex_count())
    var weights = DenseVertexMap[Int](g.vertex_count(), fill=2)
    for v in range(g.vertex_count()):
        weights.put(v, g.degree(v))
    names.put(1, "hub")
    names.put(2, "read")
    names.put(3, "write")
    assert_equal(names.at(1), String("hub"))
    var expected_names: List[String] = ["read", "write"]
    assert_equal(
        gather_vertex_properties(names, g.neighbors(1)), expected_names
    )
    var degrees: List[Int] = [1, 1]
    assert_equal(gather_vertex_properties[4](weights, g.neighbors(1)), degrees)
    weights.at(2) = 7
    names.at(1) = String("central")
    assert_equal(weights.values()[2], 7)
    assert_equal(g.degree(2), 1)
    assert_equal(names.get(1).value(), String("central"))
    assert_true(not names.get(0))
    assert_equal(names.mapped_count(), 3)


def _sparse[w: Int]() raises:
    var m = SparseVertexMap[Int, w](193)
    var reference = Dict[Int, Int]()
    var state = UInt64(329)
    for i in range(4099):
        state = state * 6364136223846793005 + 1442695040888963407
        var k = Int((state >> 29) % 193)
        var v = Int(state >> 33)
        var found = k in reference
        assert_equal(Bool(m.get(k)), found)
        if found:
            assert_equal(m.at(k), reference[k])
        if (state >> 13) % 5 < 3:
            m.put(k, v)
            reference[k] = v
        else:
            assert_equal(m.remove(k), found)
            if found:
                _ = reference.pop(k)
        assert_equal(len(m), 193)
        assert_equal(m.mapped_count(), len(reference))
        if i % 103 == 0:
            m.reserve(193)
            for vertex in range(193):
                assert_equal(m.get(vertex), reference.get(vertex))
    var copy = m.copy()
    copy.put(0, -1)
    assert_equal(m.get(0), reference.get(0))


def test_sparse_against_dict() raises:
    comptime for w in [1, 8, 16, 32, 64]:
        _sparse[w]()


def test_gather_widths_and_tails() raises:
    var x = List[Int]()
    var ids: List[Int] = [-1]
    var expected = List[Int]()
    for i in range(127):
        x.append(7 * i - 31)
    var m = DenseVertexMap[Int](x.copy())
    for i in range(130):
        var v = (23 * i + 4) % 127
        ids.append(v)
        expected.append(x[v])
        comptime for w in [1, 2, 4, 8, 16]:
            assert_equal(gather_vertex_properties[w](m, ids[1:]), expected)
    for bad in [-1, 127, Int.max, Int.min]:
        for index in range(1, 35):
            var good = ids[index]
            ids[index] = bad
            comptime for w in [1, 2, 4, 8, 16]:
                with assert_raises():
                    _ = gather_vertex_properties[w](m, ids[1:35])
            ids[index] = good
    m.values()[3] = 42
    assert_equal(m.at(3), 42)
    assert_equal(x[3], -10)


def test_scatter_checks_first() raises:
    var s = SparseVertexMap[Int](5)
    var d = DenseVertexMap[Int](5, fill=0)
    var ids: List[Int] = [1, 2, 1]
    var x: List[Int] = [8, 9, 10]
    scatter_vertex_properties(d, ids, x)
    scatter_vertex_properties(s, ids, x)
    assert_equal(d.at(1), 10)
    assert_equal(s.at(1), 10)
    assert_equal(s.mapped_count(), 2)
    assert_equal(
        gather_vertex_properties(d, ids), gather_vertex_properties(s, ids)
    )
    ids[0] = 0
    ids[2] = 5
    with assert_raises():
        scatter_vertex_properties(s, ids, x)
    with assert_raises():
        scatter_vertex_properties(d, ids, x)
    with assert_raises():
        scatter_vertex_properties(s, ids[:2], x)
    assert_true(not s.get(0))
    assert_equal(d.at(0), 0)
    with assert_raises():
        _ = gather_vertex_properties(s, ids[:2])
    with assert_raises():
        _ = s.at(3)


@fieldwise_init
struct Squares(ReadableVertexMap):
    comptime Value = Int
    var n: Int

    def __len__(self) -> Int:
        return self.n

    def get(self, v: Int) raises -> Optional[Int]:
        if v < 0 or v >= self.n:
            raise Error("out of range")
        return v * v


def test_computed_and_nested() raises:
    var ids: List[Int] = [0, 4, 2, 2]
    var want: List[Int] = [0, 16, 4, 4]
    assert_equal(gather_vertex_properties[4](Squares(5), ids), want)
    var init: List[Int] = [1, 3]
    var dense = DenseVertexMap[List[Int]](2, fill=init)
    dense.at(0).append(7)
    assert_equal(dense.at(1), init)
    var copy = dense.copy()
    copy.at(1).append(5)
    assert_equal(dense.at(1), init)


def test_empty_and_outside() raises:
    var ids = List[Int]()
    var d = DenseVertexMap[Int](0, fill=0)
    var s = SparseVertexMap[Int, 8](0)
    assert_equal(len(d), 0)
    assert_equal(len(s), 0)
    assert_equal(len(gather_vertex_properties[8](d, ids)), 0)
    scatter_vertex_properties(s, ids, ids)
    for bad in [-1, 0, Int.max]:
        with assert_raises():
            d.put(bad, 5)
        with assert_raises():
            _ = d.get(bad)
        with assert_raises():
            _ = d.at(bad)
        with assert_raises():
            s.put(bad, 5)
        with assert_raises():
            _ = s.get(bad)
        with assert_raises():
            _ = s.remove(bad)
    with assert_raises():
        _ = DenseVertexMap[Int](-1, fill=0)
    with assert_raises():
        _ = DenseVertexMap[Int](Int.max, fill=0)
    with assert_raises():
        _ = SparseVertexMap[Int](-1)
    with assert_raises():
        s.reserve(-1)
    var huge = SparseVertexMap[Int, 32](Int.max)
    huge.put(Int.max - 1, 4)
    assert_equal(huge.at(Int.max - 1), 4)
    assert_equal(huge.mapped_count(), 1)


@fieldwise_init
struct GuardedMap(WritableVertexMap):
    comptime Value = String
    var names: List[String]
    var writes: Int

    def __len__(self) -> Int:
        return len(self.names)

    def get(self, v: Int) raises -> Optional[String]:
        if v < 0 or v >= len(self):
            raise Error("out of range")
        return self.names[v].copy()

    def put(mut self, v: Int, var value: String) raises:
        if v < 0 or v >= len(self) or v == 2:
            raise Error("invalid or locked key")
        self.names[v] = value^
        self.writes += 1


def test_custom_map_validates_before_writes() raises:
    var map = GuardedMap(["a", "b", "c"], 0)
    var ids: List[Int] = [0, 0, 2, 1]
    var labels: List[String] = ["first", "last", "blocked", "after"]
    ids[3] = -1
    with assert_raises():
        scatter_vertex_properties(map, ids, labels)
    assert_equal(map.writes, 0)
    ids[3] = 1
    with assert_raises():
        scatter_vertex_properties(map, ids, labels)
    assert_equal(map.writes, 2)
    var expected: List[String] = ["last", "last", "c", "b"]
    assert_equal(gather_vertex_properties[8](map, ids), expected)
    assert_equal(labels[1], String("last"))


def test_sparse_strides_and_empty_dense_input() raises:
    var ids: List[Int] = [0, 1, 1, 1, 1, 0, 1, 1, 1, 0, 0, 2, 3, 1, 1, 0, 0]
    var dense = DenseVertexMap[Int](0, fill=0)
    comptime for w in [1, 2, 4, 8, 16]:
        with assert_raises():
            _ = gather_vertex_properties[w](dense, ids)
    var sparse = SparseVertexMap[Int, 16](Int.max)
    var keys = List[Int]()
    var values = List[Int]()
    for step in [1, 8192, (1 << 41) + 1]:
        for i in range(1, 258):
            var key = i * step
            keys.append(key)
            values.append(key ^ 42)
            sparse.put(key, key ^ 42)
    sparse.reserve(8193)
    assert_equal(gather_vertex_properties(sparse, keys), values)
    for i in range(0, len(keys), 2):
        assert_true(sparse.remove(keys[i]))
    for i in range(len(keys)):
        assert_equal(Bool(sparse.get(keys[i])), i % 2 == 1)


def _sparse_batches[p: Int]() raises:
    var s = SparseVertexMap[Int, p](Int.max)
    var keys: List[Int] = [-1]
    var expected = List[Int]()
    for i in range(65):
        var v = Int.max - 1 - (i % 37) * ((1 << 41) + 1)
        keys.append(v)
        expected.append(i % 37)
    with assert_raises():
        _ = gather_vertex_properties[8](s, keys[1:])
    scatter_vertex_properties(s, keys[1:], expected)
    for k in range(66):
        comptime for w in [1, 2, 4, 8, 16]:
            var got = gather_vertex_properties[w](s, keys[1 : 1 + k])
            assert_equal(len(got), k)
            for i in range(k):
                assert_equal(got[i], expected[i])
    for bad in [0, -1, Int.max, Int.min]:
        for i in range(1, len(keys)):
            var saved = keys[i]
            keys[i] = bad
            with assert_raises():
                _ = gather_vertex_properties[8](s, keys[1:])
            keys[i] = saved
    assert_equal(s.mapped_count(), 37)


def test_grouped_sparse_lookups() raises:
    comptime for p in [1, 8, 16, 32, 64]:
        _sparse_batches[p]()
    var s = SparseVertexMap[String, 8](4)
    s.put(1, "a")
    s.put(2, "b")
    var keys: List[Int] = [2, 1, 1, 2, 1]
    var expected: List[String] = ["b", "a", "a", "b", "a"]
    var got = gather_vertex_properties[4](s, keys)
    _ = s.remove(1)
    assert_equal(got, expected)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
