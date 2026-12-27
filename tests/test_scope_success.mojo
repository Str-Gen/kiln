from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import on_scope_success


def run(mut count: Int, mode: Int) raises -> Int:
    def add() {mut count}:
        count += 1

    with on_scope_success(add) as control:
        if mode == 1:
            return 7
        if mode == 2:
            control.disarm()
        if mode == 3:
            raise Error("failed")
        if mode == 4:
            try:
                raise Error("handled")
            except:
                pass
    return 17


def test_normal_early_and_caught() raises:
    var count = 0
    assert_equal(run(count, 0), 17)
    assert_equal(count, 1)
    assert_equal(run(count, 1), 7)
    assert_equal(count, 2)
    assert_equal(run(count, 2), 17)
    assert_equal(count, 2)
    assert_equal(run(count, 4), 17)
    assert_equal(count, 3)


def test_propagation_and_moved_guards() raises:
    var count = 0
    with assert_raises(contains="failed"):
        _ = run(count, 3)
    assert_equal(count, 0)

    def add() {mut count}:
        count += 1

    var g = on_scope_success(add)
    var moved = g^
    with moved:
        pass
    assert_equal(count, 1)
    _ = on_scope_success(add)
    assert_equal(count, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
