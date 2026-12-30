"""Shared tree storage. Only the balancing policy interprets the measure."""

from std.collections import MutSpan
from std.iter import Iterator, StopIteration

from .intrusive import HookError, _END, _FREE


def _ascending[K: Comparable](a: K, b: K) -> Bool:
    return a < b


# Zero denotes detachment. AVL caches height, treap caches subtree count.
@fieldwise_init
struct _Hook(ImplicitlyCopyable):
    var parent: Int
    var left: Int
    var right: Int
    var measure: Int


trait _TreeNode(Deinitable, Movable):
    comptime Key: Comparable & Movable & Deinitable

    def _link(ref self) -> ref[self] _Hook:
        ...

    def _key(ref self) -> ref[self] Self.Key:
        ...


struct _Tree[
    N: _TreeNode,
    o: MutOrigin,
    less: def(N.Key, N.Key) thin -> Bool,
](Movable):
    var nodes: MutSpan[Self.N, Self.o]
    var root: Int
    var size: Int

    def __init__(out self, records: MutSpan[Self.N, Self.o]) raises HookError:
        # Keep the rejecting pass read-only, even for partial overlaps.
        for i in range(len(records)):
            if records[i]._link().parent != _FREE:
                raise HookError.already_bound
        self.nodes = records
        self.root = _END
        self.size = 0
        for i in range(len(self.nodes)):
            self.nodes[i]._link().parent = _END

    def __init__(out self, *, deinit move: Self):
        self.nodes = move.nodes
        self.root = move.root
        self.size = move.size

    def __deinit__(deinit self):
        for i in range(len(self.nodes)):
            self.nodes[i]._link() = _Hook(_FREE, _END, _END, 0)

    def check(self, i: Int) raises HookError:
        if i < 0 or i >= len(self.nodes):
            raise HookError.invalid_index

    @inline(.always)
    def measure(self, i: Int) -> Int:
        return 0 if i == _END else self.nodes[i]._link().measure

    @inline(.always)
    def child[right: Bool](self, i: Int) -> Int:
        comptime if right:
            return self.nodes[i]._link().right
        else:
            return self.nodes[i]._link().left

    @inline(.always)
    def attach[right: Bool](mut self, parent: Int, child: Int):
        comptime if right:
            self.nodes[parent]._link().right = child
        else:
            self.nodes[parent]._link().left = child
        if child != _END:
            self.nodes[child]._link().parent = parent

    def replace(mut self, previous: Int, new: Int):
        var parent = self.nodes[previous]._link().parent
        if parent == _END:
            self.root = new
            if new != _END:
                self.nodes[new]._link().parent = _END
        elif self.nodes[parent]._link().left == previous:
            self.attach[False](parent, new)
        else:
            self.attach[True](parent, new)

    def rotate[left: Bool](mut self, i: Int) -> Int:
        # A left rotation promotes the right child. The inside subtree
        # changes parent but stays between the same two records in order.
        var pivot = self.child[left](i)
        var inside = self.child[not left](pivot)
        self.replace(i, pivot)
        self.attach[left](i, inside)
        self.attach[not left](pivot, i)
        return pivot

    def insert_leaf(mut self, i: Int) raises HookError -> Int:
        self.check(i)
        if self.nodes[i]._link().measure != 0:
            raise HookError.already_linked
        var parent = _END
        var here = self.root
        var left = False
        while here != _END:
            parent = here
            left = Self.less(self.nodes[i]._key(), self.nodes[here]._key())
            here = self.child[False](here) if left else self.child[True](here)
        self.nodes[i]._link() = _Hook(parent, _END, _END, 1)
        if parent == _END:
            self.root = i
        elif left:
            self.nodes[parent]._link().left = i
        else:
            self.nodes[parent]._link().right = i
        self.size += 1
        return parent

    def extreme[last: Bool](self, start: Int) -> Int:
        var i = start
        while i != _END:
            var child = self.child[last](i)
            if child == _END:
                break
            i = child
        return i

    def step[forward: Bool](self, start: Int) -> Int:
        var child = self.child[forward](start)
        if child != _END:
            return self.extreme[not forward](child)
        var i = start
        var parent = self.nodes[i]._link().parent
        while parent != _END and i == self.child[forward](parent):
            i = parent
            parent = self.nodes[i]._link().parent
        return parent

    def bound[upper: Bool](self, key: Self.N.Key) -> Int:
        var candidate = _END
        var here = self.root
        while here != _END:
            var qualifies: Bool
            comptime if upper:
                qualifies = Self.less(key, self.nodes[here]._key())
            else:
                qualifies = not Self.less(self.nodes[here]._key(), key)
            if qualifies:
                candidate = here
                here = self.nodes[here]._link().left
            else:
                here = self.nodes[here]._link().right
        return candidate

    def clear(mut self):
        var i = self.root
        while i != _END:
            var link = self.nodes[i]._link()
            if link.left != _END:
                self.nodes[i]._link().left = _END
                i = link.left
            elif link.right != _END:
                self.nodes[i]._link().right = _END
                i = link.right
            else:
                self.nodes[i]._link() = _Hook(_END, _END, _END, 0)
                i = link.parent
        self.size = 0
        self.root = _END


@fieldwise_init
struct _SlotRange[
    N: _TreeNode,
    o: MutOrigin,
    less: def(N.Key, N.Key) thin -> Bool,
    t: ImmOrigin,
    # The tree pointer keeps the view alive. This separate interior
    # origin invalidates all cursor copies on a mutating tree call.
    links: ImmOrigin,
](Copyable, Iterator, Movable):
    comptime Element = Int
    var _tree: ImmPointer[_Tree[Self.N, Self.o, Self.less], Self.t]
    var _current: Int
    var _end: Int

    def __iter__(self) -> Self:
        return self.copy()

    def __next__(mut self) raises StopIteration -> Int:
        if self._current == self._end:
            raise StopIteration()
        var i = self._current
        self._current = self._tree[].step[True](i)
        return i
