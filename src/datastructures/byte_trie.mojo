"""Uncompressed byte-keyed map; see docs/byte-trie.md for bounds and proofs."""

from std.collections import ImmSpan, Span


@fieldwise_init
struct _Node[T: Copyable & Deinitable](Copyable, Movable):
    var label: UInt8
    var parent: Int
    var child: Int
    var sibling: Int
    var value: Optional[Self.T]


struct ByteTrie[T: Copyable & Deinitable](Copyable, Movable, Sized):
    """Own byte keys and values, with sorted sparse sibling chains.

    Keys are borrowed spans of arbitrary UInt8, including empty and invalid
    UTF-8. Owned results are independent; borrow_value ties the result
    to the trie's value storage.
    Fixed-alphabet search/erase cost O(L+1); insertion is amortized O(L+1),
    with O(H+L+1) worst-case arena growth for historical node high-water H.
    Value copy/move/destruction costs are additional. Storage is O(C+1)
    metadata for retained arena capacity C, plus live values. Copy costs
    O(C+1) plus value copies, move O(1), destruction O(H+1) plus value cleanup.
    All traversals and destruction are iterative. No compression or SIMD.
    """

    var _nodes: List[_Node[Self.T]]
    var _free: Int
    var _size: Int

    def __init__(out self):
        """Create an empty map with a permanent root in O(1)."""
        self._nodes = List[_Node[Self.T]]()
        self._nodes.append(_Node[Self.T](0, -1, -1, -1, None))
        self._free = -1
        self._size = 0

    def __len__(self) -> Int:
        """Number of stored keys, O(1)."""
        return self._size

    def _child(self, parent: Int, label: UInt8) -> Int:
        var node = self._nodes[parent].child
        while node != -1 and self._nodes[node].label < label:
            node = self._nodes[node].sibling
        if node != -1 and self._nodes[node].label == label:
            return node
        return -1

    def _find(self, key: ImmSpan[UInt8, _]) -> Int:
        var node = 0
        for label in key:
            node = self._child(node, label)
            if node == -1:
                break
        return node

    def __contains__(self, key: List[UInt8]) -> Bool:
        """Borrow List input with the same contract as the span overload."""
        return self.__contains__(Span(key))

    def __contains__(self, key: ImmSpan[UInt8, _]) -> Bool:
        """Read-only exact membership, O(L+1); False for any absent key."""
        var node = self._find(key)
        return node != -1 and Bool(self._nodes[node].value)

    def get(self, key: List[UInt8]) -> Optional[Self.T]:
        """Borrow List input with the same contract as the span overload."""
        return self.get(Span(key))

    def get(self, key: ImmSpan[UInt8, _]) -> Optional[Self.T]:
        """Copy the exact value, or None if absent; O(L+1) plus value copy."""
        var node = self._find(key)
        if node == -1:
            return None
        return self._nodes[node].value.copy()

    def borrow_value(
        ref self, key: List[UInt8]
    ) raises -> ref[self._nodes[0].value.value()] Self.T:
        """Borrow a stored value with the same contract as the span overload."""
        return self.borrow_value(Span(key))

    def borrow_value(
        ref self, key: ImmSpan[UInt8, _]
    ) raises -> ref[self._nodes[0].value.value()] Self.T:
        """Borrow a stored value in O(L+1), raising for an absent key.

        A mutable trie permits mutation through the reference. The key is
        used only for lookup. End the borrow before structurally mutating,
        moving, or destroying the trie.
        """
        var node = self._find(key)
        if node == -1 or not self._nodes[node].value:
            raise Error("byte trie key not found")
        return self._nodes[node].value.value()

    def insert(mut self, key: List[UInt8], var value: Self.T) -> Bool:
        """Borrow List input with the same contract as the span overload."""
        return self.insert(Span(key), value^)

    def insert(mut self, key: ImmSpan[UInt8, _], var value: Self.T) -> Bool:
        """Consume value; insert only if absent, returning whether added.

        Duplicate keys preserve the existing value. Empty keys are valid.
        O(L+1) amortized, O(H+L+1) worst case including arena growth.
        Input key is unchanged; no snapshots are invalidated.
        """
        var parent = 0
        for label in key:
            var previous = -1
            var node = self._nodes[parent].child
            while node != -1 and self._nodes[node].label < label:
                previous = node
                node = self._nodes[node].sibling
            if node == -1 or self._nodes[node].label != label:
                var added: Int
                var entry = _Node[Self.T](label, parent, -1, node, None)
                if self._free != -1:
                    added = self._free
                    self._free = self._nodes[added].sibling
                    self._nodes[added] = entry^
                else:
                    added = len(self._nodes)
                    self._nodes.append(entry^)
                if previous == -1:
                    self._nodes[parent].child = added
                else:
                    self._nodes[previous].sibling = added
                node = added
            parent = node
        if self._nodes[parent].value:
            return False
        self._nodes[parent].value = Optional[Self.T](value^)
        self._size += 1
        return True

    def erase(mut self, key: List[UInt8]) -> Bool:
        """Borrow List input with the same contract as the span overload."""
        return self.erase(Span(key))

    def erase(mut self, key: ImmSpan[UInt8, _]) -> Bool:
        """Destroy exact value and prune dead suffix; True iff removed.

        Absent keys (including empty) return False. O(L+1) worst-case work
        plus value destruction, O(1) temporary space. Recycle dead nodes;
        retain arena capacity until clear/destruction. Snapshots stay valid.
        """
        var node = self._find(key)
        if node == -1 or not self._nodes[node].value:
            return False
        self._nodes[node].value = None
        self._size -= 1
        while (
            node != 0
            and not self._nodes[node].value
            and self._nodes[node].child == -1
        ):
            var parent = self._nodes[node].parent
            var current = self._nodes[parent].child
            var previous = -1
            while current != node:
                previous = current
                current = self._nodes[current].sibling
            if previous == -1:
                self._nodes[parent].child = self._nodes[node].sibling
            else:
                self._nodes[previous].sibling = self._nodes[node].sibling
            self._nodes[node].parent = -1
            self._nodes[node].sibling = self._free
            self._free = node
            node = parent
        return True

    def keys_with_prefix(self, prefix: List[UInt8]) -> List[List[UInt8]]:
        """Borrow List input with the same contract as the span overload."""
        return self.keys_with_prefix(Span(prefix))

    def keys_with_prefix(self, prefix: ImmSpan[UInt8, _]) -> List[List[UInt8]]:
        """Independent full keys in unsigned-byte lexicographic order.

        Empty prefix enumerates all keys; absent prefix returns an empty List.
        A stored prefix precedes its extensions. O(P+V+B+K+1) time, O(D+1)
        auxiliary storage plus output, where V is visited subtree nodes,
        B output bytes, K output keys, D maximum matching key length.
        Read-only; see contract for output allocation and retained capacities.
        """
        var result = List[List[UInt8]]()
        var root = self._find(prefix)
        if root == -1:
            return result^
        # Materialize only logical bytes, not the caller's retained capacity.
        var path = List[UInt8]()
        for label in prefix:
            path.append(label)
        if self._nodes[root].value:
            result.append(path.copy())
        var pending = List[Int]()
        pending.append(self._nodes[root].child)
        while len(pending) > 0:
            var node = pending[len(pending) - 1]
            if node == -1:
                _ = pending.pop()
                if len(pending) > 0:
                    _ = path.pop()
                continue
            pending[len(pending) - 1] = self._nodes[node].sibling
            path.append(self._nodes[node].label)
            if self._nodes[node].value:
                var key = List[UInt8](capacity=len(path))
                for label in path:
                    key.append(label)
                result.append(key^)
            pending.append(self._nodes[node].child)
        return result^

    def longest_prefix_length(self, key: List[UInt8]) -> Optional[Int]:
        """Borrow List input with the same contract as the span overload."""
        return self.longest_prefix_length(Span(key))

    def longest_prefix_length(self, key: ImmSpan[UInt8, _]) -> Optional[Int]:
        """Length of longest stored prefix, None if none; O(L+1), O(1) space.

        A stored empty key matches with length zero. Read-only; return a byte
        count, never a Unicode character count or a borrowed reference.
        """
        var result = Optional[Int]()
        var node = 0
        if self._nodes[0].value:
            result = 0
        for i in range(len(key)):
            node = self._child(node, key[i])
            if node == -1:
                break
            if self._nodes[node].value:
                result = i + 1
        return result

    def clear(mut self):
        """Release all keys, values and arena storage; remain reusable.

        O(H+1) plus value destruction; empty is valid. Snapshots stay valid.
        """
        self = Self()
