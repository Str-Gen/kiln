"""Check both list directions and the identity of every owner."""
from std.testing import assert_equal, assert_false
from datastructures import IntrusiveLists


def check_links[
    hook: Int, T: Movable & Deinitable, hooks: Int, o: MutOrigin
](view: IntrusiveLists[T, hooks, o], group: Int, ids: List[Int]) raises:
    assert_equal(view.size[hook](group), len(ids))
    var forward = view.first[hook](group)
    var backward = view.last[hook](group)
    for i in range(len(ids)):
        var a = ids[i]
        var b = ids[len(ids) - 1 - i]
        assert_equal(forward.value(), a)
        assert_equal(backward.value(), b)
        assert_equal(view.owner[hook](a).value(), group)
        forward = view.after[hook](group, a)
        backward = view.before[hook](group, b)
    assert_false(forward)
    assert_false(backward)
