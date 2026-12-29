"""Separate checked edge indexing from repeated transformed composition."""
from std.benchmark import black_box, keep
from std.testing import assert_equal

from datastructures import (
    DenseVertexMap,
    EdgePropertyMap,
    PropertyTransform,
    compose_properties,
    transform_properties,
)
from value_timing import header, measure


@fieldwise_init
struct _Price(Movable, PropertyTransform):
    comptime Input = Int
    comptime Output = Int

    def apply(self, x: Int) raises -> Int:
        return x * 7 + 3


def _shuffle(mut a: List[Int], var x: UInt32):
    for i in range(len(a) - 1, 0, -1):
        x = x * 1664525 + 1013904223
        a.swap_elements(i, Int(x) % (i + 1))


def _case(n: Int, pattern: Int) raises:
    var ids = List[Int](capacity=n)
    var data = List[Int](capacity=n)
    for i in range(n):
        ids.append(i)
        data.append(i * 19)
    var keys = ids.copy()
    if pattern:
        _shuffle(ids, 20261230)
        _shuffle(keys, 205)
    var slots = List[Int](length=n, fill=-1)
    for i in range(n):
        slots[ids[i]] = i
    var m = EdgePropertyMap[Int](ids, data.copy())
    var a = DenseVertexMap[Int](keys.copy())
    var c = compose_properties(a, m)
    var prices = transform_properties(c, _Price())

    def build() raises {ids, data} -> UInt64:
        var index = EdgePropertyMap[Int](black_box(ids), data.copy())
        keep(index)
        return UInt64(index.at(0))

    def direct() raises {data, slots, keys, n} -> UInt64:
        var code = UInt64(0)
        for i in range(black_box(n)):
            var value = data[slots[keys[i]]] * 7 + 3
            code = code * 257 + UInt64(value)
        return code

    def query() raises {prices, n} -> UInt64:
        var code = UInt64(0)
        for i in range(black_box(n)):
            code = code * 257 + UInt64(prices.get(i).value())
        return code

    assert_equal(query(), direct())
    assert_equal(build(), UInt64(data[slots[0]]))
    for sample in range(-2, 7):
        measure(
            10 * pattern, n, 1, sample, build, repetitions=max(2, 2048 // n)
        )
        measure(10 * pattern + 1, n, -1, sample, direct)
        measure(10 * pattern + 1, n, 1, sample, query)


def main() raises:
    header()
    for n in [17, 257, 4096, 65536, 1048579]:
        _case(n, 0)
        _case(n, 1)
