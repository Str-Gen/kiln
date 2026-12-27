from std.testing import TestSuite, assert_equal, assert_true, assert_false
from flyweight_model import Label
from std.memory import ArcPointer
from datastructures import FlyweightFactory, Flyweight


def same_digest(key: String) -> UInt64:
    return 17


def test_repeated_values_and_collisions() raises:
    var factory = FlyweightFactory[String, False, same_digest]()
    var other = FlyweightFactory[String, False, same_digest]()
    var seen = Dict[String, Flyweight[String]]()
    for i in range(1200):
        var value = String(i * 17 % 159)
        var handle = factory.intern(value.copy())
        assert_equal(handle.value(), value)
        if value in seen:
            assert_true(seen[value] == handle)
        else:
            seen[value.copy()] = handle.copy()
        value += " mutated"
        assert_true(handle.value() != value)
        assert_equal(len(factory), len(seen))
    var moved = factory^
    var x = moved.intern("42")
    assert_true(x == seen["42"])
    assert_false(x == other.intern("42"))
    assert_equal(moved.collect(), 0)
    assert_equal(moved.entry_count(), 159)
    assert_true(moved.intern("hello\0world") != moved.intern("hello"))


def retained(drops: ArcPointer[Int]) raises -> Flyweight[Label]:
    var a = FlyweightFactory[Label]()
    var x = a.intern(Label(5, drops))
    assert_equal(drops[], 0)
    _ = x^
    assert_equal(drops[], 0)
    var y = a.intern(Label(5, drops))
    assert_equal(drops[], 1)
    var z = a.intern(Label(6, drops))
    assert_true(y != z)
    assert_equal(len(a), 2)
    return y^


def test_move_only_retained_until_owner_or_last_handle() raises:
    var drops = ArcPointer(0)
    var held = retained(drops)
    assert_equal(held.value().id, 5)
    assert_equal(drops[], 2)
    var copy = held.copy()
    _ = held^
    assert_equal(copy.value().id, 5)
    assert_equal(drops[], 2)
    _ = copy^
    assert_equal(drops[], 3)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
