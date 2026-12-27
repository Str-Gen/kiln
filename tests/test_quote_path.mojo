from std.testing import TestSuite, assert_equal
from datastructures import write_quoted_path, quote_field, read_quoted_path


def test_output_and_round_trip() raises:
    for s in [
        String(""),
        String('a\\"b"'),
        String("café/世😀.txt"),
        String("a\0b"),
        String("  a\t\n "),
    ]:
        comptime for w in [1, 8, 16, 32, 64]:
            var outp = String("ab")
            write_quoted_path[w](outp, s)
            assert_equal(outp, String("ab") + quote_field(s))
            var p = read_quoted_path(outp, 2)
            assert_equal(p.next, outp.byte_length())
            assert_equal(p.text, s)


def test_end_of_group() raises:
    var path = String()
    for _ in range(193):
        var x = path + String('\\"suffix')
        var outp = String()
        write_quoted_path[32](outp, x)
        assert_equal(outp, quote_field[1](x))
        path += "a"


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
