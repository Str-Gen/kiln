from std.testing import TestSuite, assert_equal
from std.collections import Span
from datastructures import write_join, write_join_iter, integer_field


@fieldwise_init
struct Item(Copyable, Movable, Writable):
    var number: Int

    def write_to(self, mut writer: Some[Writer]):
        writer.write("(", self.number, ")")


def test_empty_and_grouped() raises:
    var out_text = String("before")
    var data = List[Int]()
    write_join(out_text, data, "|")
    assert_equal(out_text, "before")
    data.append(-1)
    write_join(out_text, data, "|")
    assert_equal(out_text, "before-1")
    data.append(0)
    data.append(27)
    var actual = String()
    write_join(actual, data, "::")
    assert_equal(actual, "::".join(Span(data)))
    var empty = String()
    write_join(empty, data, "")
    assert_equal(empty, "-1027")


def test_custom_values_and_formatted_items() raises:
    var data = [Item(7), Item(-1), Item(0)]
    var text = String()
    write_join(text, data, "→")
    assert_equal(text, "(7)→(-1)→(0)")
    var columns = [
        integer_field(7, width=3, zero_pad=True),
        integer_field(13, width=3, zero_pad=True),
    ]
    text = String()
    write_join(text, columns, ",")
    assert_equal(text, "007,013")


def test_iterator_at_current_position() raises:
    var values = [1, 2, 3]
    var items = iter(values)
    assert_equal(next(items), 1)
    var text = String()
    write_join_iter(text, items, "|")
    assert_equal(text, "2|3")
    write_join_iter(text, items, "|")
    assert_equal(text, "2|3")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
