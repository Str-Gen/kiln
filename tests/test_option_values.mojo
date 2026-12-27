from std.testing import TestSuite, assert_equal, assert_true, assert_false
from datastructures import (
    OptionSchema,
    OptionSource,
    OptionError,
    OptionKind,
    IntegerField,
    RealField,
    BooleanField,
    FieldError,
)


def options() raises OptionError -> OptionSchema:
    var s = OptionSchema()
    s.add("host", "h", required=True)
    s.add("port", "p", default_value=String("80"))
    s.add("name", "n", kind=OptionKind.composing, default_value=String("none"))
    s.add("debug", "d", kind=OptionKind.flag)
    s.add("weight", "w")
    return s^


def test_priority_and_readers() raises:
    var schema = options()
    var args: List[String] = ["top", "-d", "-nα", "--port=90", "--", "-v"]
    var sources = List[OptionSource]()
    sources.append(schema.command_line(args))
    sources.append(
        schema.config(
            "host=localhost\nport=70\nname=β\nname=γ\ndebug=no\nweight=1e2"
        )
    )
    sources.append(schema.config("host=other\nport=1\nport=2\nname=δ"))
    var result = schema.resolve(sources)
    sources.clear()
    assert_equal(result.count("name"), 4)
    for i in range(4):
        var values: List[String] = ["α", "β", "γ", "δ"]
        assert_equal(result.value("name", i), values[i])
    assert_equal(result.value("host"), "localhost")
    assert_equal(result.count("missing"), 0)
    var expected_text: List[String] = ["top", "-v"]
    assert_equal(result.positionals, expected_text)
    assert_false(result.defaulted("port"))
    assert_equal(result.read("port", IntegerField[.int32]()), 90)
    assert_true(result.read("debug", BooleanField()))
    assert_equal(result.read("weight", RealField()), 100)
    var bad = False
    try:
        _ = result.read("weight", IntegerField[.int16]())
    except err:
        assert_equal(
            err, OptionError.conversion(0, FieldError.trailing_bytes(1))
        )
        bad = True
    assert_true(bad)
    for i in [-1, 4]:
        var caught = False
        try:
            _ = result.value("name", i)
        except e:
            assert_equal(e, OptionError.index_out_of_range(i))
            caught = True
        assert_true(caught)


def test_repetition_required_and_compatibility() raises:
    var s = options()
    var sources = List[OptionSource]()
    for k in range(4):
        sources.clear()
        if k == 1:
            sources.append(s.config("host=a\n#comment\nhost=b"))
        if k >= 2:
            var other = OptionSchema()
            other.add("debug" if k == 2 else "new")
            sources.append(other.config("debug=1" if k == 2 else "new=x"))
        var caught = False
        try:
            _ = s.resolve(sources)
        except e:
            if k == 0:
                assert_equal(e, OptionError.required(0))
            elif k == 1:
                assert_equal(e, OptionError.repeated(0, 3))
            else:
                assert_equal(e, OptionError.incompatible(0, 1))
            caught = True
        assert_true(caught)
    sources.clear()
    sources.append(s.config("host=a"))
    var result = s.resolve(sources)
    assert_true(result.defaulted("port"))
    assert_true(result.defaulted("name"))
    assert_true(result.defaulted("debug"))
    assert_false(result.defaulted("weight"))
    assert_equal(result.value("name"), "none")
    assert_false(result.read("debug", BooleanField()))
    assert_equal(result.read("port", IntegerField[.uint16]()), 80)
    var absent = False
    try:
        _ = result.value("weight")
    except err:
        assert_equal(err, OptionError.absent())
        absent = True
    assert_true(absent)


def test_first_explicit_value_and_combined_order() raises:
    var s = options()
    for mask in range(256):
        var sources = List[OptionSource]()
        var expected = List[String]()
        for j in range(8):
            var input = String("host=head\n")
            if mask & (1 << j):
                input += String(t"port={j}\nname={j}")
                expected.append(String(t"{j}"))
            sources.append(s.config(input))
        var got = s.resolve(sources)
        assert_equal(got.defaulted("port"), not Bool(expected))
        if expected:
            assert_equal(got.value("port"), expected[0])
            assert_equal(got.count("name"), len(expected))
            for j in range(len(expected)):
                assert_equal(got.value("name", j), expected[j])
        else:
            assert_equal(got.value("port"), "80")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
