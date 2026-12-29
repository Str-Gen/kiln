"""Value transforms on concrete, sparse and user-defined maps."""
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    PropertyTransform,
    transform_properties,
    WritablePropertyMap,
    DenseVertexMap,
    SparseVertexMap,
    EdgePropertyMap,
    keyed_properties,
)


@fieldwise_init
struct _Label(Movable, PropertyTransform):
    comptime Input = Int
    comptime Output = String
    var calls: ArcPointer[Int]

    def apply(self, x: Int) raises -> String:
        self.calls[] += 1
        if x < 0:
            raise Error("negative label")
        return String("v") + String(x)


@fieldwise_init
struct _Size(Copyable, Movable, PropertyTransform):
    comptime Input = String
    comptime Output = Int

    def apply(self, text: String) raises -> Int:
        return text.byte_length()


def test_sparse_errors() raises:
    var m = SparseVertexMap[Int, 16](5)
    m.put(0, -1)
    m.put(2, 123)
    var calls = ArcPointer(0)
    var labels = transform_properties(m, _Label(calls.copy()))
    comptime assert not conforms_to(type_of(labels), WritablePropertyMap)
    assert_true(not labels.get(1))
    with assert_raises():
        _ = labels.get(5)
    assert_equal(calls[], 0)
    with assert_raises():
        _ = labels.get(0)
    assert_equal(calls[], 1)
    var sizes = transform_properties(labels, _Size())
    var alias = sizes.copy()
    assert_equal(labels.get(2).value(), String("v123"))
    assert_equal(alias.get(2).value(), 4)
    assert_true(not alias.get(3))
    assert_equal(calls[], 3)


def test_late_reads() raises:
    var data = Dict[String, String]()
    var m = keyed_properties(data)
    var writer = m.copy()
    var lens = transform_properties(m, _Size())
    assert_true(not lens.get("city"))
    writer.put("city", "Å")
    assert_equal(lens.get("city").value(), 2)
    writer.put("city", "Paris")
    assert_equal(lens.get("city").value(), 5)


def _fill[
    M: WritablePropertyMap, //
](mut m: M, key: M.Key, var v: M.Value) raises:
    m.put(key, v^)


def test_permuted_dense() raises:
    var ids = List[Int]()
    var vals = List[Int]()
    var expected = List[Int](length=373, fill=0)
    var d = DenseVertexMap[Int](373, fill=0)
    for i in range(373):
        var id = 31 * i % 373
        ids.append(id)
        vals.append(i * i)
        expected[id] = i * i
        _fill(d, id, i * i)
    var e = EdgePropertyMap[Int](ids, vals^)
    var calls = ArcPointer(0)
    var left = transform_properties(e, _Label(calls.copy()))
    var right = transform_properties(d, _Label(calls.copy()))
    for i in range(373):
        var k = (19 * i + 5) % 373
        var want = String("v") + String(expected[k])
        assert_equal(left.get(k).value(), want)
        assert_equal(right.get(k).value(), want)
    assert_equal(calls[], 746)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
