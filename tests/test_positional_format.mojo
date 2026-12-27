from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import PositionalFormat, FormatError


def test_reorder_percent_and_gaps() raises:
    var text = String("%%:%2%|%1%|%2%")
    var plan = PositionalFormat(text)
    text = "changed"
    assert_equal(plan.argument_count(), 2)
    assert_equal(plan.format(3, "π"), "%:π|3|π")
    assert_equal(plan.format(-12, "x"), "%:x|-12|x")
    assert_equal(plan.copy().format(1, "a"), "%:a|1|a")
    assert_equal(PositionalFormat("%3%").format("a", True, 7), "7")
    assert_equal(PositionalFormat("a%%b%%%%").format(), "a%b%%")
    assert_equal(PositionalFormat("").format(), "")
    assert_equal(PositionalFormat("%1%\x00%2%").format("a", "b"), "a\x00b")
    assert_equal(text, "changed")
    assert_equal(
        PositionalFormat("%2%:%1%").format(7, "k"), "{1}:{0}".format(7, "k")
    )


def test_arity_before_writer_changes() raises:
    var text = String("prefix")
    var plan = PositionalFormat("value=%1%")
    with assert_raises[FormatError]():
        plan.format_to(text)
    with assert_raises[FormatError]():
        plan.format_to(text, 1, 2)
    assert_equal(text, "prefix")
    plan.format_to(text, 23)
    assert_equal(text, "prefixvalue=23")


def test_invalid_pattern_and_index_overflow() raises:
    for s in [
        "%",
        "%0%",
        "%00%",
        "%01%",
        "%1",
        "%x%",
        "%1x%",
        "% 2%",
        "%%%",
        "%+1%",
        "abc%42x",
        "%9223372036854775808%",
    ]:
        with assert_raises[FormatError]():
            _ = PositionalFormat(s)
    var huge = PositionalFormat("%9223372036854775807%")
    assert_equal(huge.argument_count(), Int.max)
    with assert_raises[FormatError]():
        _ = huge.format(1)


def test_repeated_utf8_and_empty_values() raises:
    for count in [0, 1, 7, 64, 193, 1027]:
        var pattern = String("%%λ%1%%2%::%1%\x00") * count + "%2%"
        var plan = PositionalFormat(pattern)
        var expect = String("%λĀ::Ā\x00") * count
        var output = String("prefix")
        plan.format_to(output, "Ā", "")
        assert_equal(plan.format("Ā", ""), expect)
        assert_equal(output, "prefix" + expect)
        var empty = PositionalFormat(String("%1%") * count + "%1%")
        assert_equal(empty.format(""), "")
        assert_equal(empty.format("💡"), String("💡") * (count + 1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
