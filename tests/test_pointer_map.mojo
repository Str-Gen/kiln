from std.memory import OwnedPointer, Pointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import PointerMap, PointerContainerError


def test_sorted_map_compared_with_dictionary() raises:
    var map = PointerMap[Int, Int]()
    var model = Dict[Int, Int]()
    var s = UInt64(57)
    for j in range(4097):
        s = s * 6364136223846793005 + 1442695040888963407
        var k = Int((s >> 17) % 43) - 21
        var v = Int(s >> 33)
        if j % 5 == 0:
            var result = map.extract(k)
            assert_equal(Bool(result), k in model)
            if result:
                assert_equal(result.value()[], model.pop(k))
        elif j % 5 == 1 and k in model:
            var old = map.replace(k, OwnedPointer(v))
            assert_equal(old[], model[k])
            model[k] = v
        else:
            var owner = OwnedPointer(v)
            var address = Int(owner.ptr())
            var rejected = map.insert(k, owner^)
            assert_equal(Bool(rejected), k in model)
            if rejected:
                assert_equal(Int(rejected.value().ptr()), address)
            else:
                model[k] = v
                assert_equal(Int(Pointer(to=map[k])), address)
        assert_equal(len(map), len(model))
        assert_equal(k in map, k in model)
        var previous = -22
        for i in range(len(map)):
            var key = map.key_at(i)
            assert_true(key > previous)
            assert_equal(map[key], model[key])
            previous = key


def test_absence_and_replacement() raises:
    var map = PointerMap[String, String]()
    assert_false(Bool(map.extract("x")))
    with assert_raises[PointerContainerError]():
        _ = map["x"]
    with assert_raises[PointerContainerError]():
        _ = map.replace("x", OwnedPointer(String("lost")))
    assert_equal(len(map), 0)
    _ = map.insert("x", OwnedPointer(String("old")))
    map["x"].write(" value")
    var old = map.replace("x", OwnedPointer(String("new")))
    assert_equal(old[], "old value")
    assert_equal(map["x"], "new")
    for pos in [-1, 1, Int.max]:
        with assert_raises[PointerContainerError]():
            _ = map.key_at(pos)
    var owner = map.extract("x")
    assert_equal(owner.value()[], "new")
    assert_equal(len(map), 0)


@fieldwise_init
struct Key(Comparable, Movable):
    var rank: Int
    var identity: Int

    def __lt__(self, other: Self) -> Bool:
        return self.rank < other.rank

    def __eq__(self, other: Self) -> Bool:
        return self.rank == other.rank and self.identity == other.identity


def test_equivalent_keys_preserve_representative() raises:
    var map = PointerMap[Key, Int]()
    var owner = OwnedPointer(9)
    var address = Int(owner.ptr())
    _ = map.insert(Key(10, 12), owner^)
    for i in range(10):
        _ = map.insert(Key(i, 0), OwnedPointer(i))
    var held = map.insert(Key(10, 42), OwnedPointer(7))
    assert_equal(held.value()[], 7)
    assert_equal(map.key_at(10).identity, 12)
    var previous = map.replace(Key(10, 21), OwnedPointer(13))
    assert_equal(Int(previous.ptr()), address)
    assert_equal(map.key_at(10).identity, 12)
    assert_equal(map[Key(10, 15)], 13)
    var removed = map.extract(Key(10, 41))
    assert_equal(removed.value()[], 13)
    assert_equal(len(map), 10)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
