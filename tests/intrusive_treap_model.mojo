"""Verify every link and subtree count independently of treap traversal."""

from std.collections import ImmSpan
from std.testing import assert_equal, assert_false, assert_true

from datastructures import TreapNode, IntrusiveTreap


def _walk[
    V: Movable & Deinitable
](
    nodes: ImmSpan[TreapNode[Int, Int, V], _],
    i: Int,
    parent: Int,
    mut visited: List[Bool],
    mut order: List[Int],
    max_heap: Bool,
) raises -> Int:
    if i == -1:
        return 0
    assert_true(0 <= i < len(visited))
    assert_false(visited[i])
    visited[i] = True
    var link = nodes[i]._hook
    assert_equal(link.parent, parent)
    if parent != -1:
        var a = nodes[parent].priority
        var b = nodes[i].priority
        assert_true(a >= b if max_heap else a <= b)
    var left = _walk(nodes, link.left, i, visited, order, max_heap)
    order.append(i)
    var right = _walk(nodes, link.right, i, visited, order, max_heap)
    var count = left + right + 1
    assert_equal(link.measure, count)
    return count


def check_treap[
    V: Movable & Deinitable
](
    tree: IntrusiveTreap[Int, Int, V, _, _, _],
    keys: List[Int],
    priorities: List[Int],
    arrivals: List[Int],
    *,
    descending: Bool = False,
    max_heap: Bool = False,
) raises:
    var expected = arrivals.copy()

    def compare(i: Int, j: Int) {keys, descending} -> Bool:
        return keys[i] > keys[j] if descending else keys[i] < keys[j]

    sort[stable=True](Span(expected), compare)
    var visited = List[Bool](length=len(keys), fill=False)
    var order = List[Int]()
    var count = _walk(
        tree._tree.nodes.as_imm(), tree._tree.root, -1, visited, order, max_heap
    )
    assert_equal(count, len(arrivals))
    assert_equal(Bool(tree.root()), count != 0)
    if count:
        assert_equal(tree.root().value(), tree._tree.root)
    assert_equal(order, expected)
    assert_equal(len(tree), len(expected))
    assert_equal(tree.capacity(), len(keys))
    for i in range(len(keys)):
        assert_equal(tree.key(i), keys[i])
        assert_equal(tree.priority(i), priorities[i])
        assert_equal(tree.linked(i), visited[i])
        if not visited[i]:
            var hook = tree._tree.nodes[i]._hook
            assert_equal(hook.measure, 0)
            assert_equal(hook.left, -1)
            assert_equal(hook.right, -1)
            assert_equal(hook.parent, -1)
    for i in range(len(expected)):
        assert_equal(tree.nth(i).value(), expected[i])
        assert_equal(tree.rank(expected[i]), i)
