from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import map_keys, IntSum, inclusive_scan, ViewError


@fieldwise_init
struct _Object(Movable):
    var id: Int


def test_key_iteration_never_moves_payloads() raises:
    var rows = List[Tuple[Int, _Object]]()
    for i in range(37):
        rows.append((i % 5, _Object(i)))
    var keys = map_keys(MutSpan(rows))
    var it = iter(keys)
    var sums = inclusive_scan[IntSum](it)
    var total = 0
    var i = 0
    for key in keys:
        total += i % 5
        assert_equal(sums[i], total)
        assert_equal(key, i % 5)
        assert_equal(keys[i], key)
        i += 1
    assert_equal(len(keys), 37)
    assert_equal(rows[31][1].id, 31)


def test_move_only_keys_and_invalid_access() raises:
    var rows = List[Tuple[_Object, String]]()
    var empty = map_keys(ImmSpan(rows))
    with assert_raises(error=ViewError.index_out_of_bounds):
        _ = empty[0].id
    rows.append((_Object(2), String("item")))
    var keys = map_keys(ImmSpan(rows))
    for key in keys:
        assert_equal(key.id, 2)
    for i in [-1, 1, Int.max]:
        with assert_raises(error=ViewError.index_out_of_bounds):
            _ = keys[i].id


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
