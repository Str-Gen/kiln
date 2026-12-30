"""Number only unclaimed tokens. Keep original occurrence order and positions."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import OptionError, OptionKind, OptionSchema, OptionSource


def _schema() raises -> OptionSchema:
    var s = OptionSchema()
    s.add("command", required=True)
    s.add("items", "I", kind=OptionKind.composing)
    s.add("rest", kind=OptionKind.composing)
    s.add("verbose", "v", kind=OptionKind.flag)
    return s^


def test_precedence_and_ownership() raises:
    var schema = _schema()
    schema.positional("command")
    schema.positional("items", 2)
    schema.positional("rest", -1)
    var args: List[String] = [
        "-v",
        "build",
        "one",
        "-I",
        "two",
        "three",
        "--",
        "-v",
        "",
    ]
    var inputs = List[OptionSource]()
    inputs.append(schema.command_line(args))
    inputs.append(schema.config("items = four\ncommand = run\n"))
    args.clear()
    var positions: List[Int] = [0, 1, 2, 3, 5, 7, 8]
    for i in range(len(positions)):
        assert_equal(inputs[0][i].position, positions[i])
    var resolved = schema.resolve(inputs)
    assert_equal(resolved.value("command"), "build")
    assert_equal(resolved.value("verbose"), "1")
    assert_equal(resolved.count("items"), 4)
    for i, value in enumerate(
        [String("one"), String("two"), String("three"), String("four")]
    ):
        assert_equal(resolved.value("items", i), value)
    assert_equal(resolved.count("rest"), 2)
    assert_equal(resolved.value("rest"), "-v")
    assert_equal(resolved.value("rest", 1), "")
    assert_equal(len(resolved.positionals), 0)


def test_all_short_interleavings() raises:
    for count in range(1, 5):
        var s = _schema()
        s.positional("items", count)
        s.positional("rest", -1)
        for mask in range(256):
            var args = List[String]()
            var expected = List[String]()
            var positional = 0
            for i in range(8):
                if (mask >> i) & 1:
                    args.append("-I" + String(i))
                    expected.append("items")
                else:
                    args.append(String(i))
                    expected.append("items" if positional < count else "rest")
                    positional += 1
            var got = s.command_line(args)
            assert_equal(len(got), 8)
            for i in range(8):
                assert_equal(got[i].name, expected[i])
                assert_equal(got[i].value, String(i))
                assert_equal(got[i].position, i)


def test_invalid_bindings_and_limits() raises:
    var s = _schema()
    var args: List[String] = ["a", "-v", "b", "--", "-v"]
    assert_equal(s.command_line(args)[0].name, "")
    for name in [String("verbose"), String("absent"), String("")]:
        with assert_raises(error=OptionError.invalid_declaration()):
            s.positional(name)
    for n in [Int.min, -2, 0]:
        with assert_raises(error=OptionError.invalid_declaration()):
            s.positional("items", n)
    s.positional("items", 2)
    var copy = s.copy()
    with assert_raises(error=OptionError.unexpected_positional(4)):
        _ = s.command_line(args)
    copy.positional("rest", Int.max)
    assert_equal(copy.command_line(args)[3].name, "rest")
    s.positional("items", -1)
    with assert_raises(error=OptionError.invalid_declaration()):
        s.positional("rest")
    assert_equal(s.command_line(args)[3].name, "items")
    assert_equal(len(s.command_line(List[String]())), 0)


def test_scalar_collision_at_resolution() raises:
    var s = _schema()
    s.positional("command")
    var args: List[String] = ["run", "--command=build"]
    var inputs = List[OptionSource]()
    inputs.append(s.command_line(args))
    with assert_raises(error=OptionError.repeated(0, 1)):
        _ = s.resolve(inputs)
    inputs.clear()
    with assert_raises(error=OptionError.required(0)):
        _ = s.resolve(inputs)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
