"""Composition order, two kinds of absence, aliases and write routing."""
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from std.memory import ArcPointer
from datastructures import (
    compose_properties,
    keyed_properties,
    transform_properties,
    PropertyTransform,
    DenseVertexMap,
    EdgePropertyMap,
    SparseVertexMap,
    WritablePropertyMap,
    ReadablePropertyMap,
)


def _assign[
    M: WritablePropertyMap, //
](mut m: M, key: M.Key, var v: M.Value) raises:
    m.put(key, v^)


def _read_only(table: EdgePropertyMap[Int], keys: DenseVertexMap[Int]) raises:
    var c = compose_properties(keys, table)
    comptime assert not conforms_to(type_of(c), WritablePropertyMap)
    assert_equal(c.get(0).value(), table.at(keys.at(0)))


def test_two_permutations() raises:
    var ids = List[Int]()
    var vals = List[Int]()
    var slots = List[Int](length=257, fill=-1)
    var ind = List[Int]()
    for i in range(257):
        var id = 31 * i % 257
        ids.append(id)
        slots[id] = i
        vals.append(i - 7)
        ind.append(23 * i % 257)
    var keys = DenseVertexMap[Int](ind.copy())
    var target = EdgePropertyMap[Int](ids, vals.copy())
    _read_only(target, keys)
    var c = compose_properties(keys, target)
    var copy = c.copy()
    for i in range(4099):
        var id = (i * 37 + 3) % 257
        var j = slots[ind[id]]
        assert_equal(c.get(id).value(), vals[j])
        _assign(copy, id, i)
        vals[j] = i
        assert_equal(c.get(id).value(), i)
    for i in range(257):
        assert_equal(target.values()[i], vals[i])


def test_holes_and_invalid_steps() raises:
    var first = Dict[String, Int]()
    var m = keyed_properties(first)
    var dest = SparseVertexMap[String](5)
    var t = compose_properties(m, dest)
    assert_true(not t.get("a"))
    with assert_raises():
        t.put("a", "missing")
    assert_equal(dest.mapped_count(), 0)
    m.put("a", 3)
    m.put("b", 3)
    m.put("bad", 5)
    assert_true(not t.get("a"))
    t.put("a", "label")
    assert_equal(t.get("b").value(), String("label"))
    with assert_raises():
        _ = t.get("bad")
    with assert_raises():
        t.put("bad", "error")
    assert_equal(dest.mapped_count(), 1)
    assert_equal(dest.at(3), String("label"))
    assert_equal(len(first), 3)


@fieldwise_init
struct _Count(Movable, ReadablePropertyMap):
    comptime Key = Int
    comptime Value = Int
    var trace: ArcPointer[List[Int]]
    var stage: Int

    def get(self, k: Int) raises -> Optional[Int]:
        self.trace[].append(10 * self.stage + k)
        if k == 0:
            return None
        if k < 0:
            raise Error("negative")
        return k - 1


@fieldwise_init
struct _Text(Movable, PropertyTransform):
    comptime Input = Int
    comptime Output = String

    def apply(self, x: Int) raises -> String:
        return String(x)


def test_order() raises:
    var events = ArcPointer(List[Int]())
    var a = _Count(events.copy(), 1)
    var b = _Count(events.copy(), 2)
    var c = _Count(events.copy(), 3)
    var ab = compose_properties(a, b)
    var z = transform_properties(c, _Text())
    var all = compose_properties(ab, z)
    comptime assert not conforms_to(type_of(all), WritablePropertyMap)
    assert_true(not all.get(0))
    assert_true(not all.get(1))
    assert_equal(all.get(4).value(), String("1"))
    with assert_raises():
        _ = all.get(-1)
    assert_equal(events[], [10, 11, 20, 14, 23, 32, 9])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
