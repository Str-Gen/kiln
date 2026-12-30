from std.testing import assert_equal, assert_raises, assert_true, TestSuite
from datastructures import HashMap, HashSet


def collide(key: String) -> UInt64:
    return 7


def test_value_borrow_with_collisions_and_growth() raises:
    var table = HashMap[String, List[String], collide]()
    with assert_raises():
        _ = table.borrow_value("missing")

    assert_true(table.insert("first", ["original"]))
    assert_true(table.insert("second", ["untouched"]))
    var saved = table.get("first")
    ref first = table.borrow_value("first")
    first.append("edited")
    assert_equal(table.borrow_value("second")[0], "untouched")
    assert_equal(table.borrow_value("first")[1], "edited")
    assert_equal(len(saved.value()), 1)

    table.reserve(64)
    assert_equal(table.borrow_value("first")[1], "edited")
    assert_true(table.remove("first"))
    with assert_raises():
        _ = table.borrow_value("first")
    assert_equal(table.borrow_value("second")[0], "untouched")


def test_textbook_names() raises:
    var table = HashMap[Int, Int]()
    var keys = HashSet[Int]()
    var model = List[Int](length=50, fill=-1)
    assert_equal(Bool(table.search(3)), False)
    assert_equal(keys.search(3), False)
    var state = UInt64(5)
    for step in range(3000):
        state = state * 6364136223846793005 + 1442695040888963407
        var k = Int((state >> 32) % 50)
        if state >> 63:
            assert_equal(table.insert(k, step), model[k] < 0)
            assert_equal(keys.insert(k), model[k] < 0)
            model[k] = step
        else:
            assert_equal(table.delete(k), model[k] >= 0)
            assert_equal(keys.delete(k), model[k] >= 0)
            model[k] = -1
        for j in range(50):
            assert_equal(table.search(j).or_else(-1), model[j])
            assert_equal(keys.search(j), model[j] >= 0)
        assert_equal(len(table), len(keys))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
