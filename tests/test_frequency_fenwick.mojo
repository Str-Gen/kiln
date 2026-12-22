from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import FrequencyFenwick, FenwickTree


def _check(t: FrequencyFenwick, values: List[Int64]) raises:
    assert_equal(len(t), len(values))
    var prefix = Int64(0)
    for i in range(len(values)):
        assert_equal(t.get(i), values[i])
        assert_equal(t.prefix_sum(i), prefix)
        for _ in range(Int(values[i])):
            assert_equal(t.select(prefix), i)
            prefix += 1
    assert_equal(t.total(), prefix)
    assert_equal(t.prefix_sum(len(values)), prefix)
    assert_equal(t.select(prefix), len(t))
    assert_equal(t.select(Int64.max), len(t))


def test_every_ternary_table() raises:
    var limit = 1
    for n in range(9):
        for code in range(limit):
            var x = code
            var values = List[Int64]()
            for _ in range(n):
                values.append(Int64(x % 3))
                x //= 3
            var table = FrequencyFenwick(values)
            _check(table, values)
        limit *= 3


def test_edits_and_rollback() raises:
    var state = UInt64(6601)
    for n in [1, 2, 3, 7, 8, 9, 63, 64, 65, 257]:
        var model = List[Int64](length=n, fill=0)
        var table = FrequencyFenwick(n)
        for step in range(1024):
            state = state * 6364136223846793005 + 1442695040888963407
            var i = Int(state >> 32) % n
            var x = Int64(state % 7)
            if step % 5 == 0:
                with assert_raises():
                    table.add(i, -model[i] - 1)
            elif step % 3 == 0:
                table.set(i, x)
                model[i] = x
            else:
                table.add(i, x - model[i])
                model[i] = x
            assert_equal(table.get(i), model[i])
            if step % 17 == 0 or step % 5 == 0:
                _check(table, model)
        var copy = table.copy()
        table.set(0, model[0] + 1)
        _check(copy, model)


def test_large_zero_runs_and_extreme_totals() raises:
    var n = 65537
    var t = FrequencyFenwick(n)
    t.add(n - 1, Int64.max)
    assert_equal(t.select(0), n - 1)
    assert_equal(t.select(Int64.max - 1), n - 1)
    assert_equal(t.select(Int64.max), n)
    for i in [0, 1, n // 2, n - 1]:
        with assert_raises():
            t.add(i, 1)
        with assert_raises():
            t.add(i, Int64.min)
        assert_equal(t.total(), Int64.max)
        assert_equal(t.prefix_sum(n - 1), 0)
        assert_equal(t.prefix_sum(n), Int64.max)
    t.add(n - 1, -Int64.max)
    assert_equal(t.select(0), n)
    t.set(0, Int64.max - 1)
    t.set(n - 1, 1)
    assert_equal(t.select(Int64.max - 2), 0)
    assert_equal(t.select(Int64.max - 1), n - 1)
    with assert_raises():
        t.set(1, 1)
    with assert_raises():
        t.set(n - 1, Int64.min)
    assert_equal(t.get(1), 0)
    assert_equal(t.total(), Int64.max)
    assert_equal(t.get(n - 1), 1)
    var a: List[Int64] = [Int64.max - 1, 0, 1]
    var b = FrequencyFenwick(a)
    a.clear()
    assert_equal(b.select(Int64.max - 1), 2)


def test_invalid_and_empty() raises:
    var t = FrequencyFenwick()
    _check(t, [])
    for i in [Int.min, -1, 0, Int.max]:
        with assert_raises():
            _ = t.get(i)
        with assert_raises():
            t.add(i, 0)
        with assert_raises():
            t.set(i, 0)
    for i in [Int.min, -1, 1, Int.max]:
        with assert_raises():
            _ = t.prefix_sum(i)
    for n in [Int.min, -1, Int.max]:
        with assert_raises():
            _ = FrequencyFenwick(n)
    with assert_raises():
        _ = t.select(-1)
    with assert_raises():
        var neg: List[Int64] = [1, -1, 2]
        _ = FrequencyFenwick(neg)
    with assert_raises():
        var overflow: List[Int64] = [Int64.max, 0, 1]
        _ = FrequencyFenwick(overflow)


def test_element_storage_preflight() raises:
    with assert_raises():
        _ = FenwickTree[DType.int64](Int.max // 8 + 1)
    with assert_raises():
        _ = FenwickTree[DType.int32](Int.max // 4 + 1)
    with assert_raises():
        _ = FenwickTree[DType.int16](Int.max // 2 + 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
