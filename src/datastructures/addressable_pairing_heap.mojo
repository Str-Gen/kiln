"""Two-pass pairing heaps with weak handles. See docs/pairing-handles.md."""
from std.memory import ArcPointer
from std.memory.arc_pointer import WeakPointer


enum PairingHeapError(Equatable, ImplicitlyCopyable, Writable):
    """Empty queue, unrepresentable size, or invalid handle."""

    case empty
    case overflow
    case expired
    case foreign


@fieldwise_init
struct _Owner(Movable):
    # Only roots are held directly by heaps. Nodes retain their original
    # identity. A successful union never changes an existing parent.
    var rank: Int
    var parent: Optional[ArcPointer[Self]]


@fieldwise_init
struct _Node[T: Movable & Deinitable](Movable):
    var value: Optional[Self.T]
    var owner: ArcPointer[_Owner]
    var child: Optional[ArcPointer[Self]]
    var sibling: Optional[ArcPointer[Self]]
    # Parent for the first child, previous sibling otherwise. Never strong.
    var previous: WeakPointer[Self]


@fieldwise_init
struct PairingHandle[T: Movable & Deinitable](Copyable, Movable):
    """Opaque weak node identity. O(1) copy, no payload retention."""

    var _node: WeakPointer[_Node[Self.T]]

    def expired(self) -> Bool:
        """Return whether the original entry is gone in O(1), in any heap."""
        return self._node.strong_count() == 0


struct AddressablePairingHeap[
    T: Movable & Deinitable, before: def(T, T) thin -> Bool
](Movable, Sized):
    """A meldable queue with handles that follow transferred entries.

    Require a stable strict weak order. Ties are unordered. Use on one
    thread and end value borrows before mutation, moves or destruction.
    O(1+n+u) live storage for n nodes and u retained ownership identities.
    Each distinct expired identity held by handles retains one node block.
    """

    comptime Node = _Node[Self.T]
    comptime Link = ArcPointer[Self.Node]
    comptime Handle = PairingHandle[Self.T]

    var _root: Optional[Self.Link]
    var _owner: ArcPointer[_Owner]
    var _size: Int

    def __init__(out self):
        """Create an empty heap with a fresh identity in O(1)."""
        self._root = None
        self._owner = ArcPointer(_Owner(0, None))
        self._size = 0

    def __len__(self) -> Int:
        """Return the number of live entries in O(1)."""
        return self._size

    @staticmethod
    def _discard(var work: Optional[Self.Link]):
        # Use the sibling list as a stack. Descend one edge or destroy
        # one childless node per iteration, even for a linear chain.
        while work:
            var node = work.take()
            if node[].child:
                var first = node[].child.take()
                swap(node[].child, first[].sibling)
                first[].sibling = node^
                work = first^
            else:
                swap(work, node[].sibling)

    def __deinit__(deinit self):
        """Drop in O(1+n+u) work without recursing through heap nodes."""
        Self._discard(self._root^)
        _ = self._owner^

    @staticmethod
    def _link(var a: Self.Link, var b: Self.Link) -> Self.Link:
        # Both inputs are detached roots. Link the loser as first child.
        if Self.before(b[].value.value(), a[].value.value()):
            swap(a, b)
        if a[].child:
            a[].child.value()[].previous = WeakPointer[Self.Node](downgrade=b)
        swap(b[].sibling, a[].child)
        b[].previous = WeakPointer[Self.Node](downgrade=a)
        a[].child = b^
        return a^

    def _include(mut self, var tree: Self.Link):
        if self._root:
            tree = Self._link(self._root.take(), tree^)
        self._root = tree^

    def push(
        mut self, var value: Self.T
    ) raises PairingHeapError -> Self.Handle:
        """Consume a value and return its handle in O(1). Reject overflow."""
        if self._size == Int.max:
            raise PairingHeapError.overflow
        var node = Self.Link(
            Self.Node(value^, self._owner, None, None, WeakPointer[Self.Node]())
        )
        var key = Self.Handle(WeakPointer[Self.Node](downgrade=node))
        self._include(node^)
        self._size += 1
        return key^

    def peek(
        self,
    ) raises PairingHeapError -> ref[
        ImmOrigin(origin_of(self._root.value()[].value.value()))
    ] Self.T:
        """Borrow the top in O(1). Raise empty if no entries are live."""
        if not self._root:
            raise PairingHeapError.empty
        return self._root.value()[].value.value()

    def top_handle(self) raises PairingHeapError -> Self.Handle:
        """Return the top entry's weak identity in O(1). Raise on empty."""
        if not self._root:
            raise PairingHeapError.empty
        return Self.Handle(WeakPointer[Self.Node](downgrade=self._root.value()))

    def _owns(self, identity: ArcPointer[_Owner]) -> Bool:
        # The upgraded node owns the full chain. Borrow each parent
        # without touching its reference counts. Strictly increasing
        # ranks bound the depth by the logarithm of joined generations.
        if identity[].parent:
            return self._owns(identity[].parent.value())
        return identity is self._owner

    def contains(self, key: Self.Handle) -> Bool:
        """Check membership in O(1+log g) for g joined owner generations."""
        var node = key._node.try_upgrade()
        return Bool(node) and self._owns(node.value()[].owner)

    def meld(mut self, mut donor: Self) raises PairingHeapError:
        """Transfer all entries from a distinct donor in O(1).

        Preserve handles. Leave donor empty. Empty donor is a no-op.
        Reject size overflow before changing either heap.
        """
        if not donor._size:
            return
        if donor._size > Int.max - self._size:
            raise PairingHeapError.overflow
        if self._size == 0:
            swap(self._owner, donor._owner)
        else:
            if self._owner[].rank < donor._owner[].rank:
                swap(self._owner, donor._owner)
            if self._owner[].rank == donor._owner[].rank:
                self._owner[].rank += 1
            donor._owner[].parent = self._owner
            donor._owner = ArcPointer(_Owner(0, None))
        self._include(donor._root.take())
        self._size += donor._size
        donor._size = 0

    @staticmethod
    def _unshift(mut trees: Optional[Self.Link]) -> Self.Link:
        var first = trees.take()
        swap(trees, first[].sibling)
        first[].previous = WeakPointer[Self.Node]()
        return first^

    def _combine(mut self, node: Self.Link):
        var reversed_pairs = Optional[Self.Link]()
        while node[].child:
            var tree = Self._unshift(node[].child)
            if node[].child:
                tree = Self._link(tree^, Self._unshift(node[].child))
            swap(tree[].sibling, reversed_pairs)
            reversed_pairs = tree^
        if reversed_pairs:
            var root = Self._unshift(reversed_pairs)
            while reversed_pairs:
                root = Self._link(Self._unshift(reversed_pairs), root^)
            self._include(root^)

    def _resolve(self, key: Self.Handle) raises PairingHeapError -> Self.Link:
        var link = key._node.try_upgrade()
        if not link:
            raise PairingHeapError.expired
        if not self._owns(link.value()[].owner):
            raise PairingHeapError.foreign
        return link.take()

    def read[
        U: Movable
    ](
        self, key: Self.Handle, project: Some[def(Self.T) -> U]
    ) raises PairingHeapError -> U:
        """Return an owned projection after validating membership.

        Never retain the value borrow. Reject expired or foreign handles
        before the one projection call. O(1+log g) plus projection work.
        """
        var node = self._resolve(key)
        return project(node[].value.value())

    def clear(mut self):
        """Expire all handles and release all entries. Empty is a no-op.

        O(1+n+u) work for n entries and u retained identities. O(1+log g)
        stack for identity release, independent of the tree height.
        """
        if self._size:
            var root = Optional[Self.Link]()
            swap(self._root, root)
            self._size = 0
            Self._discard(root^)
            self._owner = ArcPointer(_Owner(0, None))

    def _detach(mut self, node: Self.Link):
        # The caller retains a strong link throughout the cut.
        if self._root.value() is node:
            self._root = None
            return
        var prev = node[].previous.try_upgrade()
        ref owner = prev.value()[]
        if node[].sibling:
            node[].sibling.value()[].previous = node[].previous
        node[].previous = WeakPointer[Self.Node]()
        # Either owning slot can precede this node, never both.
        if owner.child and owner.child.value() is node:
            owner.child = None
            swap(owner.child, node[].sibling)
        else:
            owner.sibling = None
            swap(owner.sibling, node[].sibling)

    def update(
        mut self, key: Self.Handle, var replacement: Self.T
    ) raises PairingHeapError -> Self.T:
        """Consume the replacement and return the old value under the same key.

        Reject expired or foreign handles before any change, dropping the
        incoming value. O(1+log g) for g owner generations plus O(d) for
        d children if priority decreases. No node allocation.
        """
        var node = self._resolve(key)
        var demoted = Self.before(node[].value.value(), replacement)
        var cut = demoted or (
            not (self._root.value() is node)
            and Self.before(replacement, node[].value.value())
        )
        swap(node[].value.value(), replacement)
        if cut:
            self._detach(node)
            if demoted:
                self._combine(node)
            self._include(node^)
        return replacement^

    def _remove_tree(mut self, node: Self.Link) -> Self.T:
        self._combine(node)
        self._size -= 1
        return node[].value.take()

    def erase(mut self, key: Self.Handle) raises PairingHeapError -> Self.T:
        """Transfer this value out, expiring only this node's handles.

        Reject expired or foreign handles without mutation. For d children
        and g owner generations use O(1+d+log g) time and O(1) link scratch.
        """
        var node = self._resolve(key)
        self._detach(node)
        return self._remove_tree(node)

    def pop(mut self) raises PairingHeapError -> Self.T:
        """Transfer the top and expire its handles. Raise on empty.

        O(1+d) work for d children, plus release of up to O(1+log g)
        ownership identities. Use O(1) link scratch.
        """
        if not self._root:
            raise PairingHeapError.empty
        var root = self._root.take()
        return self._remove_tree(root)
