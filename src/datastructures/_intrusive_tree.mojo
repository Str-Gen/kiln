"""Shared tree storage. Only the balancing policy interprets the measure."""

from std.collections import MutSpan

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
