"""Deterministic order statistics with repeated keys and sparse sampling."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import SampleSortError, SampleSplitters


def _check[desc: Bool](values: List[Int], buckets: Int, factor: Int) raises:
    var plan = SampleSplitters[Int, descending=desc](
        values, buckets, oversample=factor
    )
    var n = len(values)
    var b = max(1, min(n, buckets))
    assert_equal(plan.bucket_count(), b)
    assert_equal(len(plan.cuts()), b - 1)
    if b == 1:
        return
    var m = min(n, b * factor)
    var chosen = List[Int]()
    for i in range(m):
        var index = (i * n + n // 2) // m
        chosen.append(values[index])
    sort[stable=True](chosen)
    for i in range(1, b):
        var rank = (i * m + b - 1) // b - 1
        var position = m - rank - 1 if desc else rank
        assert_equal(plan.cuts()[i - 1], chosen[position])


def test_models() raises:
    var data = List[Int]()
    var x = UInt64(20261230)
    for _ in range(130):
        var saved = data.copy()
        for b in [1, 2, 3, 7, 32, 151]:
            for f in [1, 3, 8]:
                _check[False](data, b, f)
                _check[True](data, b, f)
        assert_equal(data, saved)
        x = x * 6364136223846793005 + 1442695040888963407
        data.append(Int(x >> 33) % 11)
    _check[False](List[Int](length=257, fill=3), 11, 3)


def test_checked_inputs() raises:
    var empty = List[Int]()
    for k in [0, -1, Int.min]:
        with assert_raises(error=SampleSortError.invalid_size):
            _ = SampleSplitters[Int](empty, k)
        with assert_raises(error=SampleSortError.invalid_size):
            _ = SampleSplitters[Int](empty, 3, oversample=k)
    var data = [4, 3, 7]
    var plan = SampleSplitters[Int](data, Int.max, oversample=Int.max)
    assert_equal(plan.cuts()[0], 3)
    assert_equal(plan.cuts()[1], 4)
    with assert_raises(error=SampleSortError.unordered_cuts):
        _ = SampleSplitters[Int](cuts=data)
    with assert_raises(error=SampleSortError.unordered_cuts):
        _ = SampleSplitters[Int, descending=True](cuts=data)
    var all = SampleSplitters[Int](cuts=empty)
    assert_equal(all.bucket_count(), 1)


def test_independent_strings() raises:
    var words: List[String] = ["fox", "cat", "cat", "bee"]
    var manual = SampleSplitters[String, descending=True](cuts=words)
    var copied = manual.copy()
    var plan = SampleSplitters[String](words, 2)
    words.clear()
    _ = manual^
    assert_equal(plan.cuts()[0], "cat")
    assert_equal(copied.bucket_count(), 5)
    assert_equal(copied.cuts()[0], "fox")
    assert_equal(copied.cuts()[3], "bee")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
