"""Verify every link and cached height independently of AVL traversal."""

from std.collections import ImmSpan
from std.testing import assert_equal, assert_false, assert_true

from datastructures import AVLNode, IntrusiveAVL


def _walk[
    V: Movable & Deinitable
](
    nodes: ImmSpan[AVLNode[Int, V], _],
    i: Int,
    parent: Int,
    mut visited: List[Bool],
    mut order: List[Int],
) raises -> Int:
    if i == -1:
        return 0
    assert_true(0 <= i < len(visited))
    assert_false(visited[i])
    visited[i] = True
    var link = nodes[i]._hook
    assert_equal(link.parent, parent)
    var left = _walk(nodes, link.left, i, visited, order)
    order.append(i)
    var right = _walk(nodes, link.right, i, visited, order)
    assert_true(abs(left - right) <= 1)
    var height = 1 + max(left, right)
    assert_equal(link.measure, height)
    return height


def check_avl[
    V: Movable & Deinitable
](
    tree: IntrusiveAVL[Int, V, _, _],
    keys: List[Int],
    arrivals: List[Int],
    *,
    descending: Bool = False,
) raises:
    var expected = arrivals.copy()

    def compare(i: Int, j: Int) {keys, descending} -> Bool:
        return keys[i] > keys[j] if descending else keys[i] < keys[j]

    sort[stable=True](Span(expected), compare)
    var visited = List[Bool](length=len(keys), fill=False)
    var order = List[Int]()
    var height = _walk(
        tree._tree.nodes.as_imm(), tree._tree.root, -1, visited, order
    )
    assert_equal(height, tree.height())
    assert_equal(order, expected)
    assert_equal(len(tree), len(expected))
    assert_equal(tree.capacity(), len(keys))
    for i in range(len(keys)):
        assert_equal(tree.key(i), keys[i])
        assert_equal(tree.linked(i), visited[i])
        if not visited[i]:
            var hook = tree._tree.nodes[i]._hook
            assert_equal(hook.measure, 0)
            assert_equal(hook.left, -1)
            assert_equal(hook.right, -1)
            assert_equal(hook.parent, -1)
    var forward = tree.first()
    var backward = tree.last()
    for j in range(len(expected)):
        assert_true(Bool(forward) and Bool(backward))
        assert_equal(forward.value(), expected[j])
        assert_equal(backward.value(), expected[len(expected) - 1 - j])
        forward = tree.after(forward.value())
        backward = tree.before(backward.value())
    assert_false(forward)
    assert_false(backward)
