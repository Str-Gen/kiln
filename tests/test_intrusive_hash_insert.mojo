"""Exercise collision chains and independently changing memberships."""

from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_false,
    assert_raises,
    assert_true,
)

from datastructures import HashNode, HookError, IntrusiveHash
from intrusive_hash_model import check_hash
from lifetime_probe import LifetimeProbe


def _constant(key: Int) -> UInt64:
    return UInt64.max


def _identity(key: Int) -> UInt64:
    return UInt64(key)


def _edit[
    h: Int
](
    mut table: IntrusiveHash[Int, Int, 2, _, _, grow=_],
    mut model: Dict[Int, Int],
    keys: List[Int],
    i: Int,
) raises:
    var k = keys[i]
    if k in model and model[k] == i:
        with assert_raises(error=HookError.already_linked):
            _ = table.insert[h](i)
        table.unlink[h](i)
        assert_equal(model.pop(k), i)
    else:
        var inserted = table.insert[h](i)
        assert_equal(inserted, k not in model)
        if inserted:
            model[k] = i
        else:
            assert_false(table.linked[h](i))
            with assert_raises(error=HookError.wrong_owner):
                table.unlink[h](i)


def _trace[digest: def(Int) thin -> UInt64, grow: Bool](buckets: Int) raises:
    comptime Row = HashNode[Int, Int, 2]
    var rows = List[Row]()
    var keys = List[Int]()
    for i in range(83):
        keys.append((i * 43) % 53)
        rows.append(Row(keys[i], i))
    var a = Dict[Int, Int]()
    var b = Dict[Int, Int]()
    var table = IntrusiveHash[Int, Int, 2, origin_of(rows[0]), digest, grow](
        Span(rows), buckets=buckets
    )
    var state = UInt32(20261230)
    for step in range(2048):
        state = state * 1664525 + 1013904223
        var i = Int(state >> 8) % len(keys)
        if step % 257 == 0:
            table.clear[0]()
            a.clear()
        elif (state >> 7) & 1:
            _edit[0](table, a, keys, i)
        else:
            _edit[1](table, b, keys, i)
        check_hash[0](table, keys, a)
        check_hash[1](table, keys, b)
        assert_equal(table.value(i), i)
        comptime for h in range(2):
            comptime if grow:
                assert_true(table.size[h]() <= table.bucket_count[h]())
            else:
                assert_equal(table.bucket_count[h](), buckets)
    table.clear[1]()
    check_hash[0](table, keys, a)
    check_hash[1](table, keys, Dict[Int, Int]())


def test_overlapping_records_and_hash_collisions() raises:
    comptime for grow in [False, True]:
        _trace[_constant, grow](1)
        _trace[_constant, grow](13)
        _trace[_identity, grow](5)
        _trace[_identity, grow](89)


def test_growth_steps_and_textbook_names() raises:
    comptime Row = HashNode[Int, Int, 2]
    var rows = List[Row]()
    var keys = List[Int]()
    var addresses = List[Int]()
    for i in range(300):
        keys.append(i * 7 if i < 299 else 0)
        rows.append(Row(keys[i], i))
    for i in range(300):
        addresses.append(Int(Pointer(to=rows[i].value)))
    var table = IntrusiveHash(Span(rows), buckets=3)
    var model = Dict[Int, Int]()
    var expected = 3
    for i in range(299):
        if len(model) == expected:
            # A duplicate or misuse on a full table must not resize it.
            if i:
                assert_false(table.insert(299))
                with assert_raises(error=HookError.already_linked):
                    _ = table.insert(0)
            assert_equal(table.bucket_count(), expected)
            expected *= 2
        assert_true(table.insert(i))
        model[keys[i]] = i
        assert_equal(table.bucket_count(), expected)
        assert_equal(table.bucket_count[1](), 3)
        check_hash[0](table, keys, model)
        for j in range(i + 1):
            assert_equal(table.search(keys[j]).value(), j)
            assert_equal(Int(Pointer(to=table.value(j))), addresses[j])
    assert_false(table.search(1))
    # A shrink holds until the next new key, then growth covers all members.
    table.delete(17)
    _ = model.pop(keys[17])
    table.rehash(1)
    assert_equal(table.bucket_count(), 1)
    assert_false(table.insert(299))
    assert_equal(table.bucket_count(), 1)
    assert_false(table.search(keys[17]))
    assert_true(table.insert(17))
    model[keys[17]] = 17
    assert_equal(table.bucket_count(), 299)
    check_hash[0](table, keys, model)
    with assert_raises(error=HookError.wrong_owner):
        table.delete[1](17)
    assert_true(table.insert[1](17))
    assert_equal(table.search[1](keys[17]).value(), 17)
    table.delete[1](17)
    assert_equal(table.size[1](), 0)
    assert_true(table.linked[0](17))


def test_same_key_can_name_different_records() raises:
    comptime Row = HashNode[String, String, 2]
    var rows = [Row("key", "a"), Row("key", "b")]
    var table = IntrusiveHash(Span(rows), buckets=1)
    assert_true(table.insert[0](0))
    assert_true(table.insert[1](1))
    assert_false(table.insert[1](0))
    assert_false(table.insert[0](1))
    for i in [-1, 2, Int.max]:
        with assert_raises(error=HookError.invalid_index):
            _ = table.insert(i)
        with assert_raises(error=HookError.invalid_index):
            table.unlink(i)
    assert_true(table.linked[0](0))
    assert_true(table.linked[1](1))
    _ = table^
    for i in range(2):
        assert_false(rows[i].bound())
        assert_false(rows[i].linked[0]())
        assert_false(rows[i].linked[1]())


def test_collision_edits_preserve_values() raises:
    comptime Row = HashNode[Int, LifetimeProbe, 2]
    var drops = ArcPointer(List[Int](length=65, fill=0))
    var moves = ArcPointer(0)
    var rows = List[Row]()
    var addresses = List[Int]()
    for i in range(65):
        rows.append(Row(i, LifetimeProbe(i, drops, moves)))
    for i in range(65):
        addresses.append(Int(Pointer(to=rows[i].value)))
    var before = moves[]
    var table = IntrusiveHash(Span(rows), buckets=1)
    for i in range(65):
        assert_true(table.insert[0](i))
        assert_true(table.insert[1](64 - i))
    var moved = table^
    for i in range(65):
        var slot = (31 * i) % 65
        moved.unlink[0](slot)
        assert_true(moved.linked[1](slot))
        assert_equal(moved.value(slot).id, slot)
        assert_equal(Int(Pointer(to=moved.value(slot))), addresses[slot])
        assert_equal(drops[][slot], 0)
    _ = moved^
    assert_equal(moves[], before)
    rows.clear()
    assert_equal(drops[], List[Int](length=65, fill=1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
