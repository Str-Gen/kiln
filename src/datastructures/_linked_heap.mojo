"""Nodes, ownership and handles for heaps that meld by relinking.

A heap exclusively owns every node reachable from its roots through child
and next links. Both links are null-terminated, so any heap shape is a
binary tree over (child, next). Traversals below rely only on that and use
no call stack. Allocation and reclamation are confined to _new_node and
_free_node. No pointer escapes a heap; outside code holds a HeapHandle.
"""

from std.memory import ArcPointer, OwnedPointer
from std.origin import MutUntrackedOrigin


@fieldwise_init
struct _Owner(Movable):
    # A disjoint-set node naming the heap that owns a handle. Heaps hold
    # roots. Union by rank with path halving keeps lookups at O(alpha(g)).
    var rank: Int
    var parent: Optional[ArcPointer[Self]]


def _owner_root(var node: ArcPointer[_Owner]) -> ArcPointer[_Owner]:
    while node[].parent:
        var parent = node[].parent.value()
        if parent[].parent:
            node[].parent = parent[].parent
        node = parent^
    return node^


@fieldwise_init
struct _Ticket[T: Movable & Deinitable](Movable):
    # node is None once the value has left its heap.
    var node: Optional[Pointer[_HeapNode[Self.T], MutUntrackedOrigin]]
    var owner: ArcPointer[_Owner]


@fieldwise_init
struct HeapHandle[T: Movable & Deinitable](Copyable, Movable):
    """Name one value in a heap until that value is removed.

    The handle follows its value through union and moves of the heap. It
    never keeps the value alive. Copies in O(1) name the same value.
    Use a heap and its handles on one thread.
    """

    var _ticket: ArcPointer[_Ticket[Self.T]]

    def expired(self) -> Bool:
        """Return in O(1) whether the value has left every heap."""
        return not self._ticket[].node


struct _HeapNode[T: Movable & Deinitable](Movable):
    var value: Self.T
    var parent: _Link[Self.T]
    var child: _Link[Self.T]
    var prev: _Link[Self.T]
    var next: _Link[Self.T]
    var degree: Int
    var marked: Bool
    var ticket: Optional[ArcPointer[_Ticket[Self.T]]]

    def __init__(out self, var value: Self.T):
        self.value = value^
        self.parent = None
        self.child = None
        self.prev = None
        self.next = None
        self.degree = 0
        self.marked = False
        self.ticket = None

    def take(deinit self) -> Self.T:
        if self.ticket:
            self.ticket.value()[].node = None
        return self.value^


comptime _NodePointer[T: Movable & Deinitable] = Pointer[
    _HeapNode[T], MutUntrackedOrigin
]
comptime _Link[T: Movable & Deinitable] = Optional[_NodePointer[T]]


def _new_node[T: Movable & Deinitable](var value: T) -> _NodePointer[T]:
    var owner = OwnedPointer(_HeapNode[T](value^))
    return owner^.unsafe_take_allocation().unsafe_leak()


def _free_node[T: Movable & Deinitable](node: _NodePointer[T]) -> T:
    # The node came from _new_node and has just been unlinked. Reconstruct
    # its owner to release the storage, and expire its handles.
    return (
        OwnedPointer[_HeapNode[T]](unsafe_from_raw_pointer=node)
        .into_inner()
        .take()
    )


def _free_all[T: Movable & Deinitable](var work: _Link[T]):
    """Free every node reachable from work in O(n) time and O(1) space."""
    # Rotate child edges into next edges. Each rotation puts one more node
    # on the next chain for good, so there are fewer rotations than nodes.
    while work:
        var node = work.value()
        if node[].child:
            var first = node[].child.value()
            node[].child = first[].next
            first[].next = node
            work = first
        else:
            work = node[].next
            _ = _free_node(node)


def _clone_all[T: Copyable & Deinitable](source: _Link[T]) -> _Link[T]:
    """Copy a forest with fresh nodes and no handles in O(n) time and space.

    Restore parent and prev for null-terminated sibling lists.
    """
    if not source:
        return None

    def twin(node: _NodePointer[T]) -> _NodePointer[T]:
        var result = _new_node(node[].value.copy())
        result[].degree = node[].degree
        result[].marked = node[].marked
        return result

    var root = twin(source.value())
    var pending: List[Tuple[_NodePointer[T], _NodePointer[T]]] = [
        (source.value(), root)
    ]
    while pending:
        var (old, new) = pending.pop()
        if old[].child:
            var child = twin(old[].child.value())
            child[].parent = new
            new[].child = child
            pending.append((old[].child.value(), child))
        if old[].next:
            var next = twin(old[].next.value())
            next[].parent = new[].parent
            next[].prev = new
            new[].next = next
            pending.append((old[].next.value(), next))
    return root


struct _HandleOwner(Movable):
    """Lazily created identity of one heap. No cost until a handle exists."""

    var _identity: Optional[ArcPointer[_Owner]]

    def __init__(out self):
        self._identity = None

    def issue[
        T: Movable & Deinitable
    ](mut self, node: _NodePointer[T]) -> HeapHandle[T]:
        if not self._identity:
            self._identity = ArcPointer(_Owner(0, None))
        var ticket = ArcPointer(_Ticket[T](node, self._identity.value()))
        node[].ticket = ticket
        return HeapHandle[T](ticket^)

    def find[T: Movable & Deinitable](self, handle: HeapHandle[T]) -> _Link[T]:
        """Return the live node of a handle issued here, else None."""
        var ticket = handle._ticket
        if not ticket[].node or not self._identity:
            return None
        ticket[].owner = _owner_root(ticket[].owner)
        if ticket[].owner is self._identity.value():
            return ticket[].node
        return None

    def resolve[
        T: Movable & Deinitable
    ](self, handle: HeapHandle[T]) raises -> _NodePointer[T]:
        var node = self.find(handle)
        if not node:
            raise Error("expired or foreign heap handle")
        return node.value()

    def absorb(mut self, mut other: Self):
        """Adopt every handle of other, leaving it without an identity."""
        if not other._identity:
            return
        var theirs = other._identity.take()
        if not self._identity:
            self._identity = theirs^
            return
        var ours = self._identity.value()
        if ours[].rank < theirs[].rank:
            swap(ours, theirs)
        if ours[].rank == theirs[].rank:
            ours[].rank += 1
        theirs[].parent = ours
        self._identity = ours^
