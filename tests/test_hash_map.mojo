from std.testing import assert_equal, assert_raises, assert_true, TestSuite
from datastructures import HashMap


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


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
