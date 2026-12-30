"""Independent text and streaming checks for dense vertex statements."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import write_graphviz_nodes


@fieldwise_init
struct ByteCount(Writer):
    var size: Int

    def write_string(mut self, text: StringSpan):
        self.size += text.byte_length()


def test_nodes_append_and_reject() raises:
    var out = String("existing\n")
    write_graphviz_nodes(out, 0)
    for n in [-1, Int.min]:
        with assert_raises(contains="negative"):
            write_graphviz_nodes(out, n)
    assert_equal(out, "existing\n")
    write_graphviz_nodes(out, 3)
    write_graphviz_nodes(out, 1)
    assert_equal(out, "existing\n0;\n1;\n2;\n0;\n")


def test_decimal_widths() raises:
    var expected = String()
    for n in range(261):
        var out = String()
        write_graphviz_nodes(out, n)
        assert_equal(out, expected)
        expected.write(n, ";\n")
    var bytes = ByteCount(0)
    write_graphviz_nodes(bytes, 100001)
    assert_equal(
        bytes.size, 10 * 3 + 90 * 4 + 900 * 5 + 9000 * 6 + 90000 * 7 + 8
    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
