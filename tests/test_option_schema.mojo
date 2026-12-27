from std.testing import TestSuite, assert_equal, assert_true, assert_false
from datastructures import OptionSchema, OptionKind, OptionError


def test_names_and_copy() raises:
    var schema = OptionSchema()
    var name = String("net.Bind_2-host")
    schema.add(name, "B", required=True)
    name += "x"
    schema.add("bind", "b")
    schema.add("b", "a", kind=OptionKind.composing)
    assert_equal(len(schema), 3)
    assert_true(schema.contains("net.Bind_2-host"))
    assert_false(schema.contains("a"))
    assert_false(schema.contains("Bind"))
    var second = schema.copy()
    second.add("quiet", "q", kind=OptionKind.flag)
    assert_equal(len(schema), 3)
    assert_false(schema.contains("quiet"))
    assert_equal(len(second), 4)


def reject(
    mut s: OptionSchema,
    name: StringSpan,
    short: StringSpan,
    expected: OptionError,
) raises:
    var size = len(s)
    var caught = False
    try:
        s.add(name, short)
    except err:
        assert_equal(err, expected)
        caught = True
    assert_true(caught)
    assert_equal(len(s), size)


def test_declarations_are_atomic() raises:
    var s = OptionSchema()
    s.add("port", "p")
    reject(s, "port", "q", OptionError.duplicate_name())
    reject(s, "valid", "p", OptionError.duplicate_short())
    for bad in [
        "",
        "--port",
        "a..x",
        "a.",
        "b.3",
        "two words",
        "z\x00",
        "é",
        "a=b",
        "a#b",
        "a,b",
    ]:
        reject(s, bad, "q", OptionError.invalid_name())
    for alias in ["xx", "1", "-", " ", "é"]:
        reject(s, "valid", alias, OptionError.invalid_short())
    for i in range(3):
        var caught = False
        try:
            if i == 0:
                s.add("valid", "q", default_value=String(""), required=True)
            elif i == 1:
                s.add("valid", "q", kind=OptionKind.flag, required=True)
            else:
                s.add(
                    "valid",
                    "q",
                    kind=OptionKind.flag,
                    default_value=String("0"),
                )
        except err:
            assert_equal(err, OptionError.invalid_declaration())
            caught = True
        assert_true(caught)
    s.add("valid", "q")
    assert_equal(len(s), 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
