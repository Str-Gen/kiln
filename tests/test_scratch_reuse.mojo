"""Relocation and retention under deterministic capacity changes."""
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.memory import ArcPointer
from datastructures import AlignedScratch, ScratchGrowth, AlignmentError
from lifetime_probe import LifetimeProbe


def test_model() raises:
    var row = AlignedScratch[Int, 128](0)
    var model = List[Int]()
    var cap = 0
    var x = UInt64(20261230)
    for i in range(8192):
        x = x * 6364136223846793005 + 1442695040888963407
        var n = Int(x >> 33) % 257
        var op = Int(x >> 17) % 8
        var old = cap
        var address = Int(row.span().unsafe_ptr())
        if op == 0:
            row.reserve[ScratchGrowth.exact](n)
            cap = max(cap, n)
        elif op == 1:
            row.reserve(n)
            if n > cap:
                cap = max(n, 2 * cap)
        elif op == 2:
            row.shrink_to_fit()
            cap = len(model)
        elif op == 3:
            row.reset(retain_limit=n)
            model.clear()
            if cap > n:
                cap = 0
        elif op == 4:
            var count = min(n, cap - len(model))
            row.extend(count, init_with=lambda j: j * 7)
            for _ in range(count):
                model.append(7 * len(model))
        elif len(model) < cap:
            row.append(i)
            model.append(i)
        assert_equal(row.capacity(), cap)
        assert_equal(len(row), len(model))
        if old == cap:
            assert_equal(Int(row.span().unsafe_ptr()), address)
        if cap:
            assert_equal(Int(row.span().unsafe_ptr()) % 128, 0)
        for j in range(len(model)):
            assert_equal(row.span()[j], model[j])


def test_move_only_prefix() raises:
    var drops = ArcPointer(List[Int](length=257, fill=0))
    var moves = ArcPointer(0)
    var row = AlignedScratch[LifetimeProbe, 256](0)
    var count = 0
    for i in range(257):
        var before = moves[]
        var old = row.capacity()
        row.reserve(i + 1)
        if i == old:
            assert_equal(row.capacity(), max(1, 2 * old))
            assert_true(moves[] - before >= i)
            count += i
        else:
            assert_equal(moves[], before)
        row.append(LifetimeProbe(i, drops, moves))
    assert_true(count < 2 * len(row))
    row.shrink_to_fit()
    assert_equal(row.capacity(), 257)
    var marker = moves[]
    row.reserve[ScratchGrowth.exact](64)
    row.shrink_to_fit()
    assert_equal(moves[], marker)
    row.reserve[ScratchGrowth.exact](260)
    assert_equal(row.capacity(), 260)
    for i in range(257):
        assert_equal(row.span()[i].id, i)
        assert_equal(drops[][i], 0)
    marker = moves[]
    row.reset(retain_limit=259)
    assert_equal(row.capacity(), 0)
    assert_equal(moves[], marker)
    assert_equal(len(row), 0)
    for n in drops[]:
        assert_equal(n, 1)


def test_checked_requests() raises:
    var row = AlignedScratch[String](4)
    row.append("one")
    var address = Int(row.span().unsafe_ptr())
    with assert_raises(error=AlignmentError.negative):
        row.reserve(-1)
    with assert_raises(error=AlignmentError.negative):
        row.reset(retain_limit=-1)
    with assert_raises(error=AlignmentError.overflow):
        row.reserve(Int.max)
    with assert_raises(error=AlignmentError.overflow):
        row.reserve[ScratchGrowth.exact](Int.max)
    assert_equal(len(row), 1)
    assert_equal(row.capacity(), 4)
    assert_equal(row.span()[0], "one")
    assert_equal(Int(row.span().unsafe_ptr()), address)
    row.reset(retain_limit=4)
    assert_equal(row.capacity(), 4)
    row.reset()
    assert_equal(row.capacity(), 4)
    row.shrink_to_fit()
    assert_equal(row.capacity(), 0)
    row.shrink_to_fit()
    row.reserve(1)
    row.append("again")
    assert_equal(row.span()[0], "again")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
