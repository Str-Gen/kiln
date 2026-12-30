"""Verify every direction in each chain against a key-to-slot dictionary."""

from std.testing import assert_equal, assert_false, assert_true

from datastructures import IntrusiveHash


def check_hash[
    V: Movable & Deinitable, //, h: Int
](
    table: IntrusiveHash[Int, V, 2, _, _, grow=_],
    keys: List[Int],
    expected: Dict[Int, Int],
) raises:
    var found = List[Bool](length=len(keys), fill=False)
    assert_equal(table.capacity(), len(keys))
    assert_equal(table.size[h](), len(expected))
    var count = 0
    var b = table.bucket_count[h]()
    for group in range(b):
        var slot = table._heads[h][group]
        var previous = -1
        while slot != -1:
            assert_true(0 <= slot < len(keys))
            assert_false(found[slot])
            found[slot] = True
            count += 1
            var link = table._nodes[slot]._links[h]
            assert_equal(link.bucket, group)
            assert_equal(link.prev, previous)
            assert_equal(Int(table._nodes[slot]._digest % UInt64(b)), group)
            assert_equal(expected[keys[slot]], slot)
            previous = slot
            slot = link.following
    assert_equal(count, len(expected))
    for i in range(len(keys)):
        assert_equal(table.key(i), keys[i])
        assert_equal(table.linked[h](i), found[i])
        if not found[i]:
            var link = table._nodes[i]._links[h]
            assert_equal(link.bucket, -1)
            assert_equal(link.prev, -1)
            assert_equal(link.following, -1)
