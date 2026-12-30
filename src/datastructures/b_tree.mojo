"""Owning scalar B-tree; CLRS fourth edition Chapter 18.

See docs/b-tree.md for variable-degree costs and ownership safety argument.
"""
from std.memory import OwnedPointer
from std.origin import MutUntrackedOrigin

comptime _Link = Optional[Pointer[NoneType, MutUntrackedOrigin]]


@fieldwise_init
struct _Node[T: Copyable & Deinitable](Movable):
    var keys: List[Self.T]
    var children: List[_Link]


struct BTree[T: Copyable & Deinitable & Comparable, t: Int](
    Copyable, Movable, Sized
):
    """Owning unique set under stable strict weak `<`; t >= 2.

    All returned keys are independent copies. No public references/iterators.
    Search takes O(log(n+1)) comparisons for every t. Updates add
    O(t(1+log_t(n+1))) key moves; see docs/b-tree.md for allocation costs.
    """

    var _root: _Link
    var _size: Int

    def __init__(out self):
        """Empty set, O(1); degree is validated at compile time."""
        comptime assert Self.t >= 2, "minimum degree must be >= 2"
        self._root = None
        self._size = 0

    def __init__(out self, *, copy: Self):
        """Independent O(n) key copies, O(N) node allocations, O(H) stack."""
        self._root = copy._clone(copy._root)
        self._size = copy._size

    def __init__(out self, *, deinit move: Self):
        """O(1) ownership transfer; source is consumed by Mojo."""
        self._root = move._root
        self._size = move._size

    def __deinit__(deinit self):
        self.clear()

    def _node(self, link: _Link) -> Pointer[_Node[Self.T], MutUntrackedOrigin]:
        return link.value().unsafe_bitcast[_Node[Self.T]]()

    def _allocate(self) -> _Link:
        # Transfer one initialized owning node into the exclusive tree graph.
        # Only _destroy reconstructs its owner; child links are non-owning.
        var owner = OwnedPointer(
            _Node[Self.T](
                List[Self.T](capacity=2 * Self.t - 1),
                List[_Link](capacity=2 * Self.t),
            )
        )
        var allocation = owner^.unsafe_take_allocation()
        return _Link(allocation^.unsafe_leak().unsafe_bitcast[NoneType]())

    def _destroy(self, link: _Link):
        # Children have been transferred or destroyed. During updates this node
        # is unlinked; during clear it is in exclusive postorder teardown.
        # List destruction releases only initialized live keys.
        _ = OwnedPointer[_Node[Self.T]](
            unsafe_from_raw_pointer=self._node(link)
        )

    def _clone(self, link: _Link) -> _Link:
        if not link:
            return None
        var result = self._allocate()
        for key in self._node(link)[].keys:
            self._node(result)[].keys.append(key.copy())
        for child in self._node(link)[].children:
            self._node(result)[].children.append(self._clone(child))
        return result

    def __len__(self) -> Int:
        """Unique key count; O(1), including empty trees."""
        return self._size

    def _index(self, link: _Link, key: Self.T) -> Int:
        # Binary search for the first key in the node not less than `key`.
        var node = self._node(link)
        var low = 0
        var high = len(node[].keys)
        while low < high:
            var middle = (low + high) // 2
            if node[].keys[middle] < key:
                low = middle + 1
            else:
                high = middle
        return low

    def __contains__(self, key: Self.T) -> Bool:
        """Borrow key; O(log(n+1)) comparisons, O(H) nodes; False when empty."""
        var current = self._root
        while current:
            var node = self._node(current)
            var i = self._index(current, key)
            if i < len(node[].keys) and not key < node[].keys[i]:
                return True
            if len(node[].children) == 0:
                return False
            current = node[].children[i]
        return False

    def search(self, key: Self.T) -> Bool:
        """Textbook name for `__contains__`: same result and cost."""
        return key in self

    def successor(self, key: Self.T) -> Optional[Self.T]:
        """Copy the least key greater than `key`, or None if there is none.

        `key` need not be stored. O(log(n+1)) comparisons, O(H) nodes.
        """
        return self._neighbor[True](key)

    def predecessor(self, key: Self.T) -> Optional[Self.T]:
        """Copy the greatest key less than `key`, or None if there is none.

        `key` need not be stored. O(log(n+1)) comparisons, O(H) nodes.
        """
        return self._neighbor[False](key)

    def _neighbor[after: Bool](self, key: Self.T) -> Optional[Self.T]:
        # The deepest separator next to the search path is the closest key.
        var holder: _Link = None
        var slot = 0
        var current = self._root
        while current:
            var node = self._node(current)
            var i = self._index(current, key)
            comptime if after:
                if i < len(node[].keys) and not key < node[].keys[i]:
                    i += 1
                if i < len(node[].keys):
                    holder = current
                    slot = i
            else:
                if i > 0:
                    holder = current
                    slot = i - 1
            if len(node[].children) == 0:
                break
            current = node[].children[i]
        if not holder:
            return None
        return self._node(holder)[].keys[slot].copy()

    def _split(mut self, parent: _Link, i: Int):
        var p = self._node(parent)
        var left = self._node(p[].children[i])
        var right_link = self._allocate()
        var right = self._node(right_link)
        # Pop from the end then reverse, avoiding repeated suffix shifts.
        for _ in range(Self.t - 1):
            right[].keys.append(left[].keys.pop())
        right[].keys.reverse()
        var median = left[].keys.pop()
        if len(left[].children) > 0:
            for _ in range(Self.t):
                right[].children.append(left[].children.pop())
            right[].children.reverse()
        p[].keys.insert(i, median^)
        p[].children.insert(i + 1, right_link)

    def insert(mut self, var key: Self.T) -> Bool:
        """Consume key; duplicate preserves stored key and returns False.

        O(log(n+1)) comparisons, O(H) nodes, O(t H) moves, at most H+1 new
        nodes.
        """
        if key in self:
            return False
        if not self._root:
            self._root = self._allocate()
        if len(self._node(self._root)[].keys) == 2 * Self.t - 1:
            var root = self._allocate()
            self._node(root)[].children.append(self._root)
            self._root = root
            self._split(root, 0)
        var current = self._root
        while len(self._node(current)[].children) > 0:
            var i = self._index(current, key)
            var child = self._node(current)[].children[i]
            if len(self._node(child)[].keys) == 2 * Self.t - 1:
                self._split(current, i)
                if self._node(current)[].keys[i] < key:
                    i += 1
            current = self._node(current)[].children[i]
        self._node(current)[].keys.insert(self._index(current, key), key^)
        self._size += 1
        return True

    def _merge(mut self, parent: _Link, i: Int):
        var p = self._node(parent)
        var left = self._node(p[].children[i])
        var right_link = p[].children.pop(i + 1)
        var right = self._node(right_link)
        left[].keys.append(p[].keys.pop(i))
        right[].keys.reverse()
        while len(right[].keys):
            left[].keys.append(right[].keys.pop())
        for child in right[].children:
            left[].children.append(child)
        self._destroy(right_link)

    def _borrow[leftward: Bool](mut self, parent: _Link, i: Int):
        var p = self._node(parent)
        var child = self._node(p[].children[i])
        var internal = Int(len(child[].children) > 0)
        comptime if leftward:
            var sibling = self._node(p[].children[i - 1])
            child[].keys.insert(0, p[].keys[i - 1].copy())
            p[].keys[i - 1] = sibling[].keys.pop()
            if internal:
                child[].children.insert(0, sibling[].children.pop())
        else:
            var sibling = self._node(p[].children[i + 1])
            child[].keys.append(p[].keys[i].copy())
            p[].keys[i] = sibling[].keys.pop(0)
            if internal:
                child[].children.append(sibling[].children.pop(0))

    def _extreme[maximum: Bool](self, var link: _Link) -> Self.T:
        while len(self._node(link)[].children):
            var node = self._node(link)
            link = node[].children[len(node[].children) - 1 if maximum else 0]
        var node = self._node(link)
        return node[].keys[len(node[].keys) - 1 if maximum else 0].copy()

    def _delete(mut self, link: _Link, key: Self.T):
        var node = self._node(link)
        var i = self._index(link, key)
        if i < len(node[].keys) and not key < node[].keys[i]:
            if len(node[].children) == 0:
                _ = node[].keys.pop(i)
            elif len(self._node(node[].children[i])[].keys) >= Self.t:
                var replacement = self._extreme[True](node[].children[i])
                self._delete(node[].children[i], replacement)
                node[].keys[i] = replacement^
            elif len(self._node(node[].children[i + 1])[].keys) >= Self.t:
                var replacement = self._extreme[False](node[].children[i + 1])
                self._delete(node[].children[i + 1], replacement)
                node[].keys[i] = replacement^
            else:
                self._merge(link, i)
                self._delete(node[].children[i], key)
            return
        if len(node[].children) == 0:
            return
        if len(self._node(node[].children[i])[].keys) == Self.t - 1:
            if (
                i > 0
                and len(self._node(node[].children[i - 1])[].keys) >= Self.t
            ):
                self._borrow[True](link, i)
            elif (
                i < len(node[].keys)
                and len(self._node(node[].children[i + 1])[].keys) >= Self.t
            ):
                self._borrow[False](link, i)
            else:
                if i == len(node[].keys):
                    i -= 1
                self._merge(link, i)
        self._delete(node[].children[i], key)

    def remove(mut self, key: Self.T) -> Bool:
        """Borrow key; False and no mutation if absent.

        O(log(n+1)) comparisons to find it, then O(t H) key moves.

        No node allocation or rebuilding; O(H) visited nodes and reclaimed nodes.
        """
        if key not in self:
            return False
        var root = self._root
        self._delete(root, key)
        self._size -= 1
        if len(self._node(self._root)[].keys) == 0:
            var old = self._root
            var node = self._node(old)
            if len(node[].children):
                self._root = node[].children[0]
            else:
                self._root = None
            self._destroy(old)
        return True

    def delete(mut self, key: Self.T) -> Bool:
        """Textbook name for `remove`: same result and cost."""
        return self.remove(key)

    def minimum(self) raises -> Self.T:
        """Copy least key, O(H) nodes; raise Error if empty."""
        if not self._root:
            raise Error("minimum of empty tree")
        return self._extreme[False](self._root)

    def maximum(self) raises -> Self.T:
        """Copy greatest key, O(H) nodes; raise Error if empty."""
        if not self._root:
            raise Error("maximum of empty tree")
        return self._extreme[True](self._root)

    def _walk(self, link: _Link, mut result: List[Self.T]):
        var node = self._node(link)
        for i in range(len(node[].keys)):
            if len(node[].children):
                self._walk(node[].children[i], result)
            result.append(node[].keys[i].copy())
        if len(node[].children):
            self._walk(node[].children[len(node[].keys)], result)

    def to_list(self) -> List[Self.T]:
        """Independent ascending copies; O(n) work/output, O(H) stack."""
        var result = List[Self.T](capacity=self._size)
        if self._root:
            self._walk(self._root, result)
        return result^

    def _release(self, link: _Link):
        if link:
            for child in self._node(link)[].children:
                self._release(child)
            self._destroy(link)

    def clear(mut self):
        """Destroy all keys/nodes, O(n) work, O(H) stack; reusable empty set."""
        self._release(self._root)
        self._root = None
        self._size = 0
