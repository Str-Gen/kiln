"""Sparse compressed byte-key map. See docs/blue1/radix_map.md."""

from std.collections import ImmSpan
from std.sys import size_of
from .ordered_map import MapEntry


struct _Label(Copyable, Movable, Sized):
    """Edge bytes behind a gap, so that edits at the front cost no full copy.

    The buffer has at most 4m + 16 bytes for m live ones. A rebuild sets it
    to twice the live size. After that, dropping or prepending a total of
    at least a quarter of the buffer has to precede the next rebuild. So
    dropping or prepending k bytes takes amortized O(k+1). Creating a label
    pays for its first rebuild.
    """

    var _buffer: List[UInt8]
    var _start: Int

    def __init__(out self):
        self._buffer = List[UInt8]()
        self._start = 0

    def __init__(out self, bytes: ImmSpan[UInt8, _]):
        self._buffer = List[UInt8](capacity=len(bytes))
        self._buffer.extend(bytes)
        self._start = 0

    def __len__(self) -> Int:
        return len(self._buffer) - self._start

    def __getitem__(self, i: Int) -> UInt8:
        return self._buffer[self._start + i]

    def bytes(self) -> ImmSpan[UInt8, origin_of(self._buffer[0])]:
        return Span(self._buffer)[self._start :]

    def _rebuild(mut self, gap: Int):
        var buffer = List[UInt8](capacity=gap + len(self))
        buffer.resize(gap, 0)
        buffer.extend(self.bytes())
        self._buffer = buffer^
        self._start = gap

    def drop(mut self, count: Int):
        """Remove the first count bytes, 0 <= count <= len(self)."""
        self._start += count
        if len(self._buffer) > 4 * len(self) + 16:
            self._rebuild(len(self))

    def prepend(mut self, bytes: ImmSpan[UInt8, _]):
        if len(bytes) > self._start:
            self._rebuild(len(self) + 2 * len(bytes))
        self._start -= len(bytes)
        for i in range(len(bytes)):
            self._buffer[self._start + i] = bytes[i]


@fieldwise_init
struct _Entry[T: Copyable & Deinitable](Copyable, Movable):
    var label: _Label
    var parent: Int
    var child: Int
    var sibling: Int
    var value: Optional[Self.T]


def _shared(label: _Label, key: ImmSpan[UInt8, _], start: Int) -> Int:
    var j = 0
    var limit = min(len(label), len(key) - start)
    while j < limit and label[j] == key[start + j]:
        j += 1
    return j


struct RadixMap[T: Copyable & Deinitable](Copyable, Movable, Sized):
    """Own arbitrary byte keys and values. All traversals are iterative.

    Store complete edge labels and sorted sparse sibling chains. Splitting
    and merging edges moves only bytes of the given key, amortized.
    With H arena slots and B live label bytes, storage and independent
    copying cost O(H+B+1) plus payloads. Add payload costs to operations.
    Finish value borrows before structural mutation, move or destruction.
    """

    comptime _Node = _Entry[Self.T]
    var _nodes: List[Self._Node]
    var _free: Int
    var _size: Int

    def __init__(out self):
        """Create an empty root in O(1)."""
        self._nodes = List[Self._Node](capacity=1)
        self._nodes.append(Self._Node(_Label(), -1, -1, -1, None))
        self._free = -1
        self._size = 0

    def __len__(self) -> Int:
        """Return the number of keys, zero when empty, in O(1)."""
        return self._size

    def _position(self, parent: Int, byte: UInt8) -> Tuple[Int, Int]:
        var prev = -1
        var i = self._nodes[parent].child
        while i != -1 and self._nodes[i].label[0] < byte:
            prev = i
            i = self._nodes[i].sibling
        return prev, i

    def _prefix(self, key: ImmSpan[UInt8, _]) -> Tuple[Int, Int]:
        # Return the matching subtree and excess bytes in its incoming
        # edge. Exact keys must end on a node, prefixes need not.
        var node = 0
        var start = 0
        while start < len(key):
            var _, child = self._position(node, key[start])
            if child == -1:
                return -1, 0
            ref label = self._nodes[child].label
            var take = _shared(label, key, start)
            start += take
            if take < len(label):
                if start == len(key):
                    return child, len(label) - take
                return -1, 0
            node = child
        return node, 0

    def _exact(self, key: ImmSpan[UInt8, _]) -> Int:
        var node, excess = self._prefix(key)
        return -1 if excess else node

    def __contains__(self, key: List[UInt8]) -> Bool:
        """Borrow for O(L+1) membership, including empty keys."""
        return self.__contains__(Span(key))

    def __contains__(self, key: ImmSpan[UInt8, _]) -> Bool:
        """Test exact membership in O(L+1), false on misses."""
        var node = self._exact(key)
        return node != -1 and Bool(self._nodes[node].value)

    def get(self, key: List[UInt8]) -> Optional[Self.T]:
        """Borrow for O(L+1) lookup plus value copy, None on misses."""
        return self.get(Span(key))

    def get(self, key: ImmSpan[UInt8, _]) -> Optional[Self.T]:
        """Copy the matching value in O(L+1) plus copy cost. None on misses."""
        var node = self._exact(key)
        if node == -1:
            return None
        return self._nodes[node].value.copy()

    def search(self, key: List[UInt8]) -> Optional[Self.T]:
        """Textbook name for `get`: same result and cost."""
        return self.get(Span(key))

    def search(self, key: ImmSpan[UInt8, _]) -> Optional[Self.T]:
        """Textbook name for `get`: same result and cost."""
        return self.get(key)

    def borrow_value(
        ref self, key: List[UInt8]
    ) raises -> ref[self._nodes[0].value.value()] Self.T:
        """O(L+1) exact borrow as for Span. Raise on misses."""
        return self.borrow_value(Span(key))

    def borrow_value(
        ref self, key: ImmSpan[UInt8, _]
    ) raises -> ref[self._nodes[0].value.value()] Self.T:
        """Borrow the payload in O(L+1). Raise on a miss, including absent empty.

        Mutable map permits mutation. End before map edits, moves or destruction.
        """
        var node = self._exact(key)
        if node == -1 or not self._nodes[node].value:
            raise Error("radix key not found")
        return self._nodes[node].value.value()

    def longest_prefix_length(self, key: List[UInt8]) -> Optional[Int]:
        """Borrow the key as for Span. O(L+1). None if no prefix matches."""
        return self.longest_prefix_length(Span(key))

    def longest_prefix_length(self, key: ImmSpan[UInt8, _]) -> Optional[Int]:
        """Return longest stored prefix length, zero for empty, None on failure.

        O(L+1) time and constant space. Exact keys count as prefixes.
        """
        var result = Optional[Int]()
        if self._nodes[0].value:
            result = 0
        var start = 0
        var node = 0
        while start < len(key):
            var _, child = self._position(node, key[start])
            if child == -1:
                break
            ref edge = self._nodes[child].label
            if _shared(edge, key, start) != len(edge):
                break
            start += len(edge)
            node = child
            if self._nodes[node].value:
                result = start
        return result

    def _reserve(mut self, var count: Int) raises:
        # Count only the one or two new entries which cannot reuse slots.
        var slot = self._free
        while slot != -1 and count:
            count -= 1
            slot = self._nodes[slot].sibling
        comptime limit = Int.max // size_of[Self._Node]()
        if count > limit - len(self._nodes):
            raise Error("radix arena overflow")
        var need = len(self._nodes) + count
        if need > self._nodes.capacity():
            self._nodes.reserve(
                min(limit, max(need, self._nodes.capacity() * 2))
            )

    def _allocate(mut self, var node: Self._Node) -> Int:
        if self._free == -1:
            self._nodes.append(node^)
            return len(self._nodes) - 1
        var i = self._free
        self._free = self._nodes[i].sibling
        self._nodes[i] = node^
        return i

    def _link(mut self, parent: Int, prev: Int, node: Int):
        if prev == -1:
            self._nodes[parent].child = node
        else:
            self._nodes[prev].sibling = node

    def _split_edge(
        mut self,
        parent: Int,
        prev: Int,
        child: Int,
        key: ImmSpan[UInt8, _],
        start: Int,
        take: Int,
        var value: Self.T,
    ) raises:
        var cut = start + take
        self._reserve(1 if cut == len(key) else 2)
        var middle = Self._Node(
            _Label(key[start:cut]),
            parent,
            child,
            self._nodes[child].sibling,
            None,
        )
        var branch = self._allocate(middle^)
        self._link(parent, prev, branch)
        self._nodes[child].parent = branch
        self._nodes[child].sibling = -1
        self._nodes[child].label.drop(take)
        if cut == len(key):
            self._nodes[branch].value = Optional[Self.T](value^)
            return
        var leaf = self._allocate(
            Self._Node(
                _Label(key[cut:]), branch, -1, -1, Optional[Self.T](value^)
            )
        )
        if key[cut] < self._nodes[child].label[0]:
            self._nodes[branch].child = leaf
            self._nodes[leaf].sibling = child
        else:
            self._nodes[child].sibling = leaf

    def insert(mut self, key: List[UInt8], var value: Self.T) raises -> Bool:
        """Consume value as for Span. Return false on duplicates."""
        return self.insert(Span(key), value^)

    def insert(
        mut self, key: ImmSpan[UInt8, _], var value: Self.T
    ) raises -> Bool:
        """Consume value, inserting only if absent. Empty is a valid key.

        Reject arena overflow before edits. O(L+1) amortized. A single call
        can take O(H+L+S+1) time and space when it moves the arena of H slots
        or the S bytes left on a split edge.
        """
        var parent = 0
        var start = 0
        while start < len(key):
            var prev, child = self._position(parent, key[start])
            if child == -1 or self._nodes[child].label[0] != key[start]:
                self._reserve(1)
                var leaf = Self._Node(
                    _Label(key[start:]),
                    parent,
                    -1,
                    child,
                    Optional[Self.T](value^),
                )
                var i = self._allocate(leaf^)
                self._link(parent, prev, i)
                self._size += 1
                return True
            var take = _shared(self._nodes[child].label, key, start)
            if take < len(self._nodes[child].label):
                self._split_edge(parent, prev, child, key, start, take, value^)
                self._size += 1
                return True
            start += take
            parent = child
        if self._nodes[parent].value:
            return False
        self._nodes[parent].value = Optional[Self.T](value^)
        self._size += 1
        return True

    def _recycle(mut self, node: Int):
        self._nodes[node] = Self._Node(_Label(), -1, -1, self._free, None)
        self._free = node

    def _collapse(mut self, node: Int):
        if node == 0 or self._nodes[node].value:
            return
        var child = self._nodes[node].child
        if child == -1 or self._nodes[child].sibling != -1:
            return
        var parent = self._nodes[node].parent
        var prev, _ = self._position(parent, self._nodes[node].label[0])
        # The collapsed edge is part of the erased key, the child's may be
        # much longer. Only move the former.
        var front = _Label()
        swap(front, self._nodes[node].label)
        self._nodes[child].label.prepend(front.bytes())
        self._nodes[child].parent = parent
        self._nodes[child].sibling = self._nodes[node].sibling
        self._link(parent, prev, child)
        self._recycle(node)

    def erase(mut self, key: List[UInt8]) -> Bool:
        """Remove an exact key as for Span. Return false on misses."""
        return self.erase(Span(key))

    def erase(mut self, key: ImmSpan[UInt8, _]) -> Bool:
        """Drop one exact payload and compress. Empty key is valid.

        Return false on misses. O(L+1) amortized. A single call can take
        O(L+S+1) time and space when it moves the S bytes of a merged edge.
        """
        var node = self._exact(key)
        if node == -1 or not self._nodes[node].value:
            return False
        self._nodes[node].value = None
        self._size -= 1
        if node != 0 and self._nodes[node].child == -1:
            var parent = self._nodes[node].parent
            var prev, _ = self._position(parent, self._nodes[node].label[0])
            self._link(parent, prev, self._nodes[node].sibling)
            self._recycle(node)
            node = parent
        self._collapse(node)
        return True

    def delete(mut self, key: List[UInt8]) -> Bool:
        """Textbook name for `erase`: same result and cost."""
        return self.erase(Span(key))

    def delete(mut self, key: ImmSpan[UInt8, _]) -> Bool:
        """Textbook name for `erase`: same result and cost."""
        return self.erase(key)

    def _least(self, var node: Int) -> MapEntry[List[UInt8], Self.T]:
        # A key precedes its extensions, and every leaf holds a value.
        while not self._nodes[node].value:
            node = self._nodes[node].child
        return self._entry(node)

    def _greatest(self, var node: Int) -> MapEntry[List[UInt8], Self.T]:
        var child = self._nodes[node].child
        while child != -1:
            node = child
            child = self._nodes[node].sibling
            if child == -1:
                child = self._nodes[node].child
        return self._entry(node)

    def _entry(self, node: Int) -> MapEntry[List[UInt8], Self.T]:
        return MapEntry(self._key(node), self._nodes[node].value.value().copy())

    def minimum(self) raises -> MapEntry[List[UInt8], Self.T]:
        """Copy the entry with the least key in unsigned byte order.

        O(R+1) worst case for a result key of R bytes, plus the value copy.
        Raise when empty.
        """
        if not self._size:
            raise Error("radix map is empty")
        return self._least(0)

    def maximum(self) raises -> MapEntry[List[UInt8], Self.T]:
        """Copy the entry with the greatest key in unsigned byte order.

        O(A(R+1)) worst case for a result key of R bytes and A <= 256 children
        per node, plus the value copy. Raise when empty.
        """
        if not self._size:
            raise Error("radix map is empty")
        return self._greatest(0)

    def successor(
        self, key: List[UInt8]
    ) -> Optional[MapEntry[List[UInt8], Self.T]]:
        """Borrow List input with the same contract as the span overload."""
        return self.successor(Span(key))

    def successor(
        self, key: ImmSpan[UInt8, _]
    ) -> Optional[MapEntry[List[UInt8], Self.T]]:
        """Copy the entry with the least key greater than query, or None.

        O(A(L+1)+R) worst case for a result key of R bytes and A <= 256
        children per node, plus the value copy. The query key need not be
        present.
        """
        var found = -1
        var node = 0
        var start = 0
        while start < len(key):
            var _, child = self._position(node, key[start])
            if child == -1:
                break
            ref label = self._nodes[child].label
            var take = _shared(label, key, start)
            start += take
            if take < len(label) and (
                start == len(key) or label[take] > key[start]
            ):
                found = child
                break
            if self._nodes[child].sibling != -1:
                found = self._nodes[child].sibling
            if take < len(label):
                break
            node = child
        else:
            if self._nodes[node].child != -1:
                found = self._nodes[node].child
        if found == -1:
            return None
        return self._least(found)

    def predecessor(
        self, key: List[UInt8]
    ) -> Optional[MapEntry[List[UInt8], Self.T]]:
        """Borrow List input with the same contract as the span overload."""
        return self.predecessor(Span(key))

    def predecessor(
        self, key: ImmSpan[UInt8, _]
    ) -> Optional[MapEntry[List[UInt8], Self.T]]:
        """Copy the entry with the greatest key less than query, or None.

        O(A(L+R+1)) worst case for a result key of R bytes and A <= 256
        children per node, plus the value copy. The query key need not be
        present.
        """
        # The result ends in the last subtree before the search path, or at
        # the last stored proper prefix if that lies deeper.
        var node = 0
        var subtree = -1
        var prefix = -1
        var start = 0
        while start < len(key):
            var before, child = self._position(node, key[start])
            if before != -1:
                subtree = before
                prefix = -1
            elif self._nodes[node].value:
                prefix = node
            if child == -1:
                break
            ref label = self._nodes[child].label
            var take = _shared(label, key, start)
            start += take
            if take < len(label):
                if start < len(key) and label[take] < key[start]:
                    subtree = child
                    prefix = -1
                break
            node = child
        if prefix != -1:
            return self._entry(prefix)
        if subtree != -1:
            return self._greatest(subtree)
        return None

    def _key(self, var node: Int) -> List[UInt8]:
        var length = 0
        var i = node
        while i:
            length += len(self._nodes[i].label)
            i = self._nodes[i].parent
        var key = List[UInt8](length=length, fill=0)
        while node:
            ref edge = self._nodes[node].label
            length -= len(edge)
            for j in range(len(edge)):
                key[length + j] = edge[j]
            node = self._nodes[node].parent
        return key^

    def _after_subtree(self, root: Int, var node: Int) -> Int:
        while node != root:
            var next = self._nodes[node].sibling
            if next != -1:
                return next
            node = self._nodes[node].parent
        return -1

    def _next(self, root: Int, node: Int) -> Int:
        var child = self._nodes[node].child
        if child != -1:
            return child
        return self._after_subtree(root, node)

    def keys_with_prefix(self, prefix: List[UInt8]) -> List[List[UInt8]]:
        """Return detached sorted keys as for Span. Empty prefix matches all."""
        return self.keys_with_prefix(Span(prefix))

    def keys_with_prefix(self, prefix: ImmSpan[UInt8, _]) -> List[List[UInt8]]:
        """Return full matching keys in unsigned lexicographic order.

        Missing prefix gives no keys. O(1+prefix length+result keys+result
        bytes) time and constant auxiliary space besides the detached result.
        """
        var result = List[List[UInt8]]()
        var root, _ = self._prefix(prefix)
        var node = root
        while node != -1:
            if self._nodes[node].value:
                result.append(self._key(node))
            node = self._next(root, node)
        return result^

    def clear(mut self):
        """Release all values, labels and arena slots. O(H+1) plus destruction.
        """
        self = Self()
