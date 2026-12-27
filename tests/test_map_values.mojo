from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import map_values, ViewError


def test_selected_updates_and_bounds() raises:
    var rows = List[Tuple[String, Int]]()
    for i in range(32):
        rows.append((String(i % 3), i * 2))
    var values = map_values(MutSpan(rows)[2:29])
    var alias = values.copy()
    for ref v in values:
        v += 7
    alias[0] = 42
    assert_equal(values[0], 42)
    var it = iter(map_values(ImmSpan(rows)))
    for i in range(32):
        assert_equal(rows[i][0], String(i % 3))
        var expected = 42 if i == 2 else (
            i * 2 + 7 if 2 < i and i < 29 else i * 2
        )
        assert_equal(it.bounds()[0], 32 - i)
        assert_equal(next(it), expected)
    for i in [Int.min, -1, 27, Int.max]:
        with assert_raises(error=ViewError.index_out_of_bounds):
            _ = values[i]


@fieldwise_init
struct _Record(Movable):
    var value: Int


def test_move_only_values() raises:
    var rows = List[Tuple[Int, _Record]]()
    for i in range(6):
        rows.append((i, _Record(3 * i)))
    var values = map_values(MutSpan(rows))
    for ref value in values:
        value.value += 1
    values[3].value = 17
    assert_equal(rows[3][1].value, 17)
    assert_equal(rows[5][1].value, 16)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
