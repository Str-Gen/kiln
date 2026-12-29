"""Associated keys, shared dictionaries, heavy collisions and missing reads."""
from std.hash import Hasher
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    keyed_properties,
    ReadablePropertyMap,
    WritablePropertyMap,
)


@fieldwise_init
struct _Arc(Equatable, Hashable, ImplicitlyCopyable):
    var u: Int
    var v: Int

    def __eq__(self, other: Self) -> Bool:
        return self.u == other.u and self.v == other.v

    def __hash__(self, mut hasher: Some[Hasher]):
        Int(3).__hash__(hasher)


def _put[
    M: WritablePropertyMap, //
](mut m: M, key: M.Key, var v: M.Value) raises:
    m.put(key, v^)


def _find[
    M: ReadablePropertyMap, //
](m: M, key: M.Key) raises -> Optional[M.Value]:
    return m.get(key)


def _check_const(table: Dict[_Arc, Int], expected: List[Optional[Int]]) raises:
    var view = keyed_properties(table)
    comptime assert not conforms_to(type_of(view), WritablePropertyMap)
    for i in range(len(expected)):
        var key = _Arc(i // 17, i % 17)
        assert_equal(_find(view, key), table.find(key))
        assert_equal(_find(view, key), expected[i])


def test_growth() raises:
    var table = Dict[_Arc, Int]()
    var expected = List[Optional[Int]](length=289, fill=None)
    var view = keyed_properties(table)
    assert_equal(len(view), 0)
    var count = 0
    for i in range(1734):
        var p = 137 * i % 289
        var key = _Arc(p // 17, p % 17)
        assert_equal(_find(view, key), expected[p])
        if i % 5:
            count += Int(not expected[p])
            _put(view, key, -i)
            expected[p] = -i
        assert_equal(len(view), count)
    _check_const(table, expected)


def test_late_updates() raises:
    var amounts = Dict[String, List[Int]]()
    var key = String("one")
    amounts[key.copy()] = [1]
    var view = keyed_properties(amounts)
    var alias = view.copy()
    var snapshot = _find(view, key)
    _put(alias, key, [2, 3])
    assert_equal(snapshot.value(), [1])
    assert_equal(view.get(key).value(), [2, 3])
    assert_true(not view.get("absent"))
    assert_equal(len(view), 1)
    assert_equal(amounts[key], [2, 3])


def test_optional_values() raises:
    var table = Dict[Int, Optional[Int]]()
    var view = keyed_properties(table)
    assert_true(not view.get(4))
    view.put(4, None)
    var result = view.get(4)
    assert_true(Bool(result))
    assert_true(not result.value())
    assert_equal(len(view), 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
