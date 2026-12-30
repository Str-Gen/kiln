"""Use independent sequence and dictionary equality and exact scaling."""

from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import json_equal, JSONAccessError
from json_edit_model import document


def test_dict_and_list_models() raises:
    for k in range(64):
        var a = Dict[String, Int]()
        var b = Dict[String, Int]()
        var x = List[Int]()
        var y = List[Int]()
        var ax = List[String]()
        var ay = List[String]()
        var bx = List[String]()
        var by = List[String]()
        for i in range(6):
            var j = 5 - i
            var p = (k >> i) & 1
            var q = ((k >> j) & 1) + Int(k % 3 == 0 and j == 1)
            a[String(i)] = p
            b[String(j)] = q
            x.append(p)
            y.append(q)
            ax.append(String('"', i, '":', p))
            ay.append(String('"', j, '":', q))
            bx.append(String(p))
            by.append(String(q))
        var lhs = document(String("{") + StringSpan(",").join(ax) + "}")
        var rhs = document(String("{") + StringSpan(",").join(ay) + "}")
        assert_equal(json_equal(lhs, rhs), a == b)
        var left = document(String("[") + StringSpan(",").join(bx) + "]")
        var right = document(String("[") + StringSpan(",").join(by) + "]")
        assert_equal(json_equal(left, right), x == y)


def test_kinds_and_decoded_values() raises:
    var cases: List[String] = [
        "true",
        "false",
        "null",
        "1",
        "0",
        "[]",
        "{}",
        '""',
        '"1"',
        '"é"',
        '"e\\u0301"',
    ]
    for i in range(len(cases)):
        for j in range(len(cases)):
            assert_equal(
                json_equal(document(cases[i]), document(cases[j])), i == j
            )
    var a = document('{"a":[1e0,{"x":"\\u03b1"}],"b":null}')
    var b = document('{"b":null,"\\u0061":[1.00,{"x":"α"}]}')
    assert_true(json_equal(a, b))
    assert_true(json_equal(a, b, left_node=1, right_node=2))
    assert_false(json_equal(a, b, left_node=1))


def test_decimal_scale() raises:
    for i in range(-135, 136):
        for e in range(-6, 7):
            var a = document(String(i, "e", e))
            var b = document(String(i * 1000, ".00e", e - 3))
            var c = document(String(i * 1000 + 1, "e", e - 3))
            assert_true(json_equal(a, b))
            assert_true(json_equal(b, a))
            assert_false(json_equal(a, c))
    var lhs: List[String] = [
        "0",
        "1.0",
        "0.1000",
        "1e-2",
        "9007199254740993",
        "1.00000000000000001",
        "-1.0",
        "-1e1",
    ]
    var rhs: List[String] = [
        "-0.00E+99",
        "10e-1",
        "1E-01",
        "0.010",
        "9007199254740992",
        "1.0",
        "1.0",
        "-10.0",
    ]
    for i in range(len(lhs)):
        assert_equal(
            json_equal(document(lhs[i]), document(rhs[i])), i < 4 or i == 7
        )


def test_unbounded_exponents_and_depth() raises:
    var nines = String("9") * 30000
    var next_power = String("1") + String("0") * 30000
    var a = document("1e" + next_power)
    var b = document("10e" + nines)
    assert_true(json_equal(a, b))
    assert_false(json_equal(a, document("1e" + nines)))
    assert_true(
        json_equal(document("0.1e-" + nines), document("1e-" + next_power))
    )
    assert_false(json_equal(a, document("-1e" + next_power)))
    var open = String("[") * 12000
    var close = String("]") * 12000
    assert_true(
        json_equal(document(open + "0" + close), document(open + "-0" + close))
    )


def test_ambiguous_names_and_invalid_ids() raises:
    var mixed = document('[1,{"a":2,"\\u0061":3}]')
    var one = document("1")
    assert_true(json_equal(mixed, one, left_node=1))
    with assert_raises(error=JSONAccessError.ambiguous_key):
        _ = json_equal(one, mixed)
    with assert_raises(error=JSONAccessError.ambiguous_key):
        _ = json_equal(mixed, mixed)
    for i in [-1, len(mixed), Int.max]:
        with assert_raises(error=JSONAccessError.invalid_node):
            _ = json_equal(mixed, mixed, right_node=i)
        with assert_raises(error=JSONAccessError.invalid_node):
            _ = json_equal(mixed, mixed, left_node=i)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
