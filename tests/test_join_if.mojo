from std.testing import TestSuite, assert_equal
from datastructures import join_bytes_if, join_bytes


def test_order_and_empty_fields() raises:
    var fields: List[List[UInt8]] = [[], [1, 2], [], [3], [], [4]]
    var sep: List[UInt8] = [0, 255]
    var seen = List[Int]()

    def accept(x: List[UInt8]) {mut seen} -> Bool:
        seen.append(len(x))
        return len(x) != 2

    var got = join_bytes_if(fields, sep, accept)
    var expected: List[UInt8] = [0, 255, 0, 255, 3, 0, 255, 0, 255, 4]
    var calls: List[Int] = [0, 2, 0, 1, 0, 1]
    assert_equal(got, expected)
    assert_equal(seen, calls)
    got[0] = 1
    assert_equal(sep[0], 0)
    assert_equal(len(fields[0]), 0)


def test_all_or_none() raises:
    var fields = List[List[UInt8]]()
    var sep: List[UInt8] = [44]
    for i in range(64):
        var all = join_bytes_if(
            fields, sep, lambda (x: List[UInt8]) -> Bool: True
        )
        assert_equal(all, join_bytes(fields, sep))
        var none = join_bytes_if(
            fields, sep, lambda (x: List[UInt8]) -> Bool: False
        )
        assert_equal(len(none), 0)
        fields.append([UInt8(i)])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
