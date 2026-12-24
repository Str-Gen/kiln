"""Three-valued states, independent bit planes and partial word batches."""

from std.collections import BitSet
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import TriBool, TriBoolColumn, DynamicBitSet, BitOrder

comptime F = TriBool.false_value
comptime T = TriBool.true_value
comptime U = TriBool.unknown


def _model(op: Int, a: TriBool, b: TriBool) -> TriBool:
    if op == 0:
        if a == F or b == F:
            return F
        return T if a == T and b == T else U
    if op == 1:
        if a == T or b == T:
            return T
        return F if a == F and b == F else U
    if op == 4:
        return U if a == U else (T if a == F else F)
    if a == U or b == U:
        return U
    return T if (a == b) == (op == 3) else F


def test_scalar_tables_and_boolean_subset() raises:
    for x in [F, T, U]:
        assert_equal(~x, _model(4, x, U))
        assert_equal(~~x, x)
        assert_equal(x.value_or(False), x == T)
        assert_equal(x.value_or(True), x != F)
        for y in [F, T, U]:
            assert_equal(x & y, _model(0, x, y))
            assert_equal(x | y, _model(1, x, y))
            assert_equal(x ^ y, _model(2, x, y))
            assert_equal(x.logical_equal(y), _model(3, x, y))
            assert_equal(~(x & y), (~x) | (~y))
            if x != U and y != U:
                var a = x == T
                var b = y == T
                assert_equal(x & y, TriBool.from_bool(a and b))
                assert_equal(x | y, TriBool.from_bool(a or b))
                assert_equal(x ^ y, TriBool.from_bool(a != b))
    assert_true(U == U)
    assert_equal(U.logical_equal(U), U)


def _verify[
    width: Int
](result: TriBoolColumn, op: Int, a: List[TriBool], b: List[TriBool]) raises:
    var n = len(a)
    assert_equal(len(result), n)
    var truth = result.truth_mask()
    var valid = result.validity_mask()
    var nt = 0
    var nf = 0
    for i in range(n):
        var x = _model(op, a[i], b[i])
        nt += Int(x == T)
        nf += Int(x == F)
        assert_equal(result.get(i), x)
        assert_equal(truth.test(i), x == T)
        assert_equal(valid.test(i), x != U)
    if n % 64:
        for words in [
            truth.to_blocks(BitOrder.lsb_first),
            valid.to_blocks(BitOrder.lsb_first),
        ]:
            assert_equal(words[len(words) - 1] >> UInt64(n % 64), UInt64(0))
    assert_equal(result.count[width](T), nt)
    assert_equal(result.count[width](F), nf)
    assert_equal(result.count[width](U), n - nt - nf)
    assert_equal(result.any(), T if nt else (F if nf == n else U))
    assert_equal(result.all(), F if nf else (T if nt == n else U))


def test_columns_at_word_boundaries_and_tail_groups() raises:
    var choices: List[TriBool] = [F, T, U]
    var state = UInt64(17)
    for n in [
        0,
        1,
        2,
        7,
        9,
        63,
        64,
        65,
        127,
        128,
        129,
        255,
        256,
        257,
        511,
        512,
        513,
        1023,
        2049,
    ]:
        var a = List[TriBool]()
        var b = List[TriBool]()
        for _ in range(n):
            state = state * 6364136223846793005 + 1442695040888963407
            a.append(choices[Int(state % 3)])
            b.append(choices[Int((state >> 32) % 3)])
        var x = TriBoolColumn(a)
        var y = TriBoolColumn(b)
        comptime for w in [1, 2, 4, 8]:
            _verify[w](x.logical_and[w](y), 0, a, b)
            _verify[w](x.logical_or[w](y), 1, a, b)
            _verify[w](x.logical_xor[w](y), 2, a, b)
            _verify[w](x.logical_equal[w](y), 3, a, b)
            _verify[w](x.logical_not[w](), 4, a, b)
            _verify[w](x.logical_equal[w](x), 3, a, a)
        _verify[1](x & y, 0, a, b)
        _verify[1](x | y, 1, a, b)
        _verify[1](x ^ y, 2, a, b)
        _verify[1](~x, 4, a, b)


def test_mask_import_canonicalization_and_ownership() raises:
    var truth = DynamicBitSet(130, True)
    var valid = DynamicBitSet(130)
    valid.set(64)
    valid.set(129)
    truth.reset(129)
    var column = TriBoolColumn.from_masks(truth, valid)
    assert_equal(truth.count(), 129)
    truth.reset_all()
    valid.flip_all()
    assert_equal(column.count(T), 1)
    assert_equal(column.count(F), 1)
    assert_equal(column.count(U), 128)
    assert_equal(column.get(64), T)
    assert_equal(column.get(129), F)
    var independent = column.copy()
    var t = column.truth_mask()
    var v = column.validity_mask()
    assert_equal(t.count(), 1)
    assert_equal(v.count(), 2)
    t.flip_all()
    v.flip_all()
    column.set(64, U)
    assert_equal(independent.get(64), T)
    assert_equal(column.get(64), U)
    assert_equal(column.truth_mask().count(), 0)
    assert_equal(column.validity_mask().count(), 1)


def test_stdlib_bitset_overlap_and_point_updates() raises:
    var a = BitSet[257]()
    var b = BitSet[257]()
    var x = TriBoolColumn(257, F)
    var y = TriBoolColumn(257, F)
    for j in range(5000):
        var i = (j * 37) % 257
        if j % 5 < 2:
            a.set(i)
            x.set(i, T)
        else:
            a.clear(i)
            x.set(i, F)
        if j % 7 < 3:
            b.set(i)
            y.set(i, T)
        else:
            b.clear(i)
            y.set(i, F)
        assert_equal(x.get(i), TriBool.from_bool(a.test(i)))
        assert_equal(y.get(i), TriBool.from_bool(b.test(i)))
    assert_equal(x.count(.true_value), len(a))
    assert_equal(y.count(.true_value), len(b))
    var either = a.union(b)
    var both = a.intersection(b)
    var only = a.difference(b)
    var z = x.logical_or[4](y)
    var w = x.logical_and[4](y)
    var q = x.logical_and[4](~y)
    for i in range(257):
        assert_equal(z.get(i), TriBool.from_bool(either.test(i)))
        assert_equal(w.get(i), TriBool.from_bool(both.test(i)))
        assert_equal(q.get(i), TriBool.from_bool(only.test(i)))


def test_empty_fills_limits_and_mismatches() raises:
    var x = TriBoolColumn()
    assert_equal(x.any(), F)
    assert_equal(x.all(), T)
    for s in [T, F, U]:
        var y = TriBoolColumn(67, s)
        assert_equal(y.count(s), 67)
        assert_equal(y.any(), s)
        assert_equal(y.all(), s)
        with assert_raises():
            y.set(-1, F)
        with assert_raises():
            y.set(67, T)
        with assert_raises():
            _ = y.get(67)
        assert_equal(y.count(s), 67)
        with assert_raises():
            _ = x.logical_or[8](y)
    with assert_raises():
        _ = TriBoolColumn(-1)
    with assert_raises():
        _ = TriBoolColumn.from_masks(DynamicBitSet(14), DynamicBitSet(15))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
