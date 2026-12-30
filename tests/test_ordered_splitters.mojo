"""Compare stable sample quantiles including equivalence classes."""

from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import OrderedSplitters, SampleOrder, SampleSortError
from sample_order_model import Order, SampleTag, ordered_model


def test_regular() raises:
    var rows = List[SampleTag]()
    for n in range(49):
        comptime for mode in range(3):
            for requested in [1, 2, 7, 61]:
                for factor in [1, 3, 8]:
                    var b = max(1, min(n, requested))
                    var m = min(n, b * factor)
                    var chosen = List[SampleTag]()
                    for i in range(m):
                        chosen.append(rows[(2 * i + 1) * n // (2 * m)])
                    var standard = chosen.copy()
                    sort[stable=True](standard, Order[mode].less)
                    ordered_model[mode](chosen)
                    var plan = OrderedSplitters[Order[mode]](
                        rows, requested, oversample=factor
                    )
                    assert_equal(plan.bucket_count(), b)
                    assert_equal(len(plan.cuts()), b - 1)
                    for j in range(1, b):
                        var index = (j * m + b - 1) // b - 1
                        assert_equal(plan.cuts()[j - 1].tag, chosen[index].tag)
                        assert_equal(standard[index].tag, chosen[index].tag)
        rows.append(SampleTag((17 * n + n * n) % 29, n))


def test_validation() raises:
    comptime Plan = OrderedSplitters[Order[2]]
    var empty = List[SampleTag]()
    with assert_raises(error=SampleSortError.invalid_size):
        _ = Plan(empty, 0)
    with assert_raises(error=SampleSortError.invalid_size):
        _ = Plan(empty, 1, oversample=-1)
    var rows = [SampleTag(6, 0), SampleTag(1, 1), SampleTag(3, 2)]
    var plan = Plan(cuts=rows)
    var copy = plan.copy()
    rows[0].key = 4
    with assert_raises(error=SampleSortError.unordered_cuts):
        _ = Plan(cuts=rows)
    assert_equal(plan.cuts()[0].key, 6)
    assert_equal(copy.cuts()[1].key, 1)
    var huge = Plan(rows, Int.max, oversample=Int.max)
    assert_equal(huge.cuts()[0].tag, 1)
    assert_equal(huge.cuts()[1].tag, 2)
    assert_equal(Plan(cuts=empty).bucket_count(), 1)


struct ByLength(SampleOrder):
    comptime Key = String

    @staticmethod
    def less(a: String, b: String) -> Bool:
        return a.byte_length() < b.byte_length()


def test_owns_strings() raises:
    var words: List[String] = [String("ccc"), "d", "aa", "bb"]
    var plan = OrderedSplitters[ByLength](words, 4)
    words.clear()
    assert_equal(plan.cuts()[0], "d")
    assert_equal(plan.cuts()[1], "aa")
    assert_equal(plan.cuts()[2], "bb")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
