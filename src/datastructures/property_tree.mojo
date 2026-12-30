"""Ordered string properties with stable node handles and literal paths."""
from std.memory import OwnedPointer
from .slot_arena import SlotArena, SlotKey


enum PropertyKind(Equatable, ImplicitlyCopyable, Writable):
    """Serialization hint. Tree edits always permit data beside children."""

    case automatic
    case text
    case object
    case array


enum PropertyError(Equatable, ImplicitlyCopyable, Writable):
    """Position, path or representation failure, before publishing a result."""

    case invalid_node
    case invalid_index
    case erase_root
    case invalid_path
    case unsupported_ini
    case duplicate_key
    case unsupported_json
    case invalid_limit
    case depth_limit
    case output_limit


struct PropertyPath(Copyable, Movable, Sized):
    """An owned sequence of nonempty property names, empty for the root."""

    var _parts: List[String]

    def __init__(
        out self, text: StringSpan, *, separator: StringSpan = "."
    ) raises PropertyError:
        """Split at a nonempty literal separator. Reject empty components.

        No escaping. Require O(1+b) space for b input bytes and O(1+b)
        time at fixed separator length. Own all parts after construction.
        """
        if not separator:
            raise PropertyError.invalid_path
        self._parts = List[String]()
        if text:
            for part in text.split(separator):
                if not part:
                    raise PropertyError.invalid_path
                self._parts.append(String(part))

    def __len__(self) -> Int:
        """Count path components in O(1)."""
        return len(self._parts)


comptime _INDEX_THRESHOLD = 32
comptime _Lookup = Dict[String, Int]


@fieldwise_init
struct _Entry(Movable):
    var parent: Int
    var key: String
    var value: String
    var kind: PropertyKind
    var children: List[Int]
    var first: Optional[OwnedPointer[_Lookup]]


struct PropertyTree(Copyable, Movable, Sized):
    """An always-present root and ordered children with repeated keys.

    Every node owns its strings. Only erasure invalidates live SlotKey
    positions, including all descendants of the erased node. Positions
    survive owner moves, but a deep copy has a new identity. No value
    borrows escape. See docs/property-tree.md for costs and invariants.
    """

    var _arena: SlotArena[_Entry]

    def __init__(
        out self,
        var value: String = "",
        *,
        kind: PropertyKind = PropertyKind.automatic,
    ):
        """Own an unnamed root. O(1) plus the input value copy if needed."""
        self._arena = SlotArena[_Entry]()
        _ = self._arena.insert(
            _Entry(-1, String(), value^, kind, List[Int](), None)
        )

    def __init__(out self, *, copy: Self):
        """Iteratively copy n live nodes and b string bytes in expected O(n+b).
        """
        self = copy._clone(0)

    def clone_subtree(self, position: SlotKey) raises PropertyError -> Self:
        """Copy the selected node into a fresh tree with an unnamed root.

        Validate the position first. A leaf gives a one-node tree.
        Copy data, hints and ordered descendants with new positions.
        Expected O(n+b) time and storage for n nodes and b string bytes.
        """
        return self._clone(self._index(position))

    def _clone(self, root: Int) -> Self:
        ref start = self._node(root)
        var result = Self(start.value.copy(), kind=start.kind)
        var stack: List[Tuple[Int, Int]] = [(root, 0)]
        while stack:
            var (old, fresh) = stack.pop()
            for j in self._node(old).children:
                ref item = self._node(j)
                var slot = result._append(
                    fresh, item.key.copy(), item.value.copy(), item.kind
                )
                if item.children:
                    stack.append((j, slot))
        return result^

    def __len__(self) -> Int:
        """Count live nodes including the root in O(1)."""
        return len(self._arena)

    def root(self) -> SlotKey:
        """Return the permanent root position in O(1)."""
        return self._arena._key(0)

    def contains(self, position: SlotKey) -> Bool:
        """Check owner and generation in O(1)."""
        return self._arena.contains(position)

    def _index(self, position: SlotKey) raises PropertyError -> Int:
        if not self.contains(position):
            raise PropertyError.invalid_node
        return position._slot

    def _node(
        ref self, i: Int
    ) -> ref[self._arena._slots[0].value.value()] _Entry:
        # Internal links are live indices in this arena.
        return self._arena._slots[i].value.value()

    def parent(
        self, position: SlotKey
    ) raises PropertyError -> Optional[SlotKey]:
        """Get a live node's parent in O(1), or None for root."""
        var i = self._node(self._index(position)).parent
        if i < 0:
            return None
        return self._arena._key(i)

    def key(self, position: SlotKey) raises PropertyError -> String:
        """Copy the name at a live position in O(1+bytes). Root has no name."""
        return self._node(self._index(position)).key.copy()

    def value(self, position: SlotKey) raises PropertyError -> String:
        """Copy the data at a live position in O(1+bytes)."""
        return self._node(self._index(position)).value.copy()

    def kind(self, position: SlotKey) raises PropertyError -> PropertyKind:
        """Return a live node's serialization hint in O(1)."""
        return self._node(self._index(position)).kind

    def set_value(
        mut self, position: SlotKey, var value: String
    ) raises PropertyError:
        """Replace only the data of a live node in O(1) plus any value copy."""
        var i = self._index(position)
        self._node(i).value = value^

    def set_kind(
        mut self, position: SlotKey, kind: PropertyKind
    ) raises PropertyError:
        """Set a live node's hint in O(1). Check compatibility when writing."""
        var i = self._index(position)
        self._node(i).kind = kind

    def child_count(self, parent: SlotKey) raises PropertyError -> Int:
        """Count a live node's direct children in O(1)."""
        return len(self._node(self._index(parent)).children)

    def child(
        self, parent: SlotKey, index: Int
    ) raises PropertyError -> SlotKey:
        """Get a live parent's child at zero-based index in O(1)."""
        ref ids = self._node(self._index(parent)).children
        if index < 0 or index >= len(ids):
            raise PropertyError.invalid_index
        return self._arena._key(ids[index])

    def _reindex(mut self, i: Int):
        # Only wide sibling lists pay for an index. The ordered list
        # remains authoritative for duplicate occurrences.
        if len(self._node(i).children) < _INDEX_THRESHOLD:
            self._node(i).first = None
            return
        var entries = _Lookup()
        for j in self._node(i).children:
            _ = entries.setdefault(self._node(j).key.copy(), j)
        self._node(i).first = OwnedPointer(entries^)

    def _first(self, i: Int, name: String) -> Int:
        ref index = self._node(i).first
        if index:
            return index.value()[].get(name, -1)
        return self._find(i, name)

    def _find(self, i: Int, name: StringSpan, var occurrence: Int = 0) -> Int:
        for j in self._node(i).children:
            if self._node(j).key == name:
                if occurrence == 0:
                    return j
                occurrence -= 1
        return -1

    def find(
        self, parent: SlotKey, name: StringSpan, occurrence: Int = 0
    ) raises PropertyError -> Optional[SlotKey]:
        """Find a name in sibling order. Nonnegative occurrence starts at zero.

        Check parent then occurrence. Return None if absent. Worst-case
        time linear in child count plus name bytes compared. The first
        match uses O(1+name bytes) scratch for an indexed sibling list.
        """
        var i = self._index(parent)
        if occurrence < 0:
            raise PropertyError.invalid_index
        var j: Int
        if not occurrence and self._node(i).first:
            j = self._first(i, String(name))
        else:
            j = self._find(i, name, occurrence)
        if j < 0:
            return None
        return self._arena._key(j)

    def _append(
        mut self, i: Int, var key: String, var value: String, kind: PropertyKind
    ) -> Int:
        var j = self._arena.insert(
            _Entry(i, key^, value^, kind, List[Int](), None)
        )._slot
        self._node(i).children.append(j)
        var count = len(self._node(i).children)
        if count == _INDEX_THRESHOLD:
            self._reindex(i)
        elif count > _INDEX_THRESHOLD:
            var name = self._node(j).key.copy()
            _ = self._node(i).first.value()[].setdefault(name^, j)
        return j

    def append(
        mut self,
        parent: SlotKey,
        var name: String,
        var value: String = "",
        *,
        kind: PropertyKind = PropertyKind.automatic,
    ) raises PropertyError -> SlotKey:
        """Append to a live parent. Repeated names are allowed.

        Expected amortized O(1) for bounded names besides string copies.
        O(s) worst-case growth or collision chain at s slots.
        """
        var i = self._index(parent)
        var j = self._append(i, name^, value^, kind)
        return self._arena._key(j)

    def insert(
        mut self,
        parent: SlotKey,
        index: Int,
        var name: String,
        var value: String = "",
        *,
        kind: PropertyKind = PropertyKind.automatic,
    ) raises PropertyError -> SlotKey:
        """Insert before index in [0,child_count] after validating parent.

        Shift indices and rebuild the name index in expected linear
        sibling time for bounded names, plus append costs. Keep handles.
        """
        var i = self._index(parent)
        if index < 0 or index > len(self._node(i).children):
            raise PropertyError.invalid_index
        var key = self._arena.insert(
            _Entry(i, name^, value^, kind, List[Int](), None)
        )
        self._node(i).children.insert(index, key._slot)
        self._reindex(i)
        return key^

    def reverse_children(mut self, parent: SlotKey) raises PropertyError:
        """Reverse a live node's direct children. Retain every position.

        Do nothing for zero or one child. Expected linear sibling
        time and scratch including indexed name bytes. See F381.
        """
        var i = self._index(parent)
        if len(self._node(i).children) > 1:
            self._node(i).children.reverse()
            self._reindex(i)

    def sort_children(mut self, parent: SlotKey) raises PropertyError:
        """Stably order a live parent's children by name, keeping all handles.

        Skip rows of size zero and one. O(d log(d+1)) comparisons
        and O(1+d) scratch for d children.
        """
        var i = self._index(parent)
        if len(self._node(i).children) < 2:
            return
        var ids = self._node(i).children.copy()

        def before(a: Int, b: Int) {self} -> Bool:
            return self._node(a).key < self._node(b).key

        sort[stable=True](Span(ids), before)
        # Equal names keep their relative order, including the first.
        self._node(i).children = ids^

    def sort_children[
        K: Movable & Deinitable
    ](
        mut self,
        parent: SlotKey,
        *,
        key: Some[def(String, String) raises -> K],
        less: Some[def(K, K) -> Bool],
    ) raises:
        """Stably order by keys projected once per child from name and value.

        Validate the parent, then skip rows of size zero and one.
        Project in sibling order before mutation. Require a strict
        weak ordering. Use O(d log(d+1)) comparisons, O(1+d) scratch
        and d keys, plus the first-match index rebuild as in F381.
        """
        var i = self._index(parent)
        var n = len(self._node(i).children)
        if n < 2:
            return
        var keys = List[K](capacity=n)
        var order = List[Int](capacity=n)
        for j in self._node(i).children:
            ref item = self._node(j)
            order.append(len(keys))
            keys.append(key(item.key, item.value))

        def before(a: Int, b: Int) {keys, less} -> Bool:
            return less(keys[a], keys[b])

        sort[stable=True](Span(order), before)
        # Each sorted offset maps to its old ID. Reuse order for
        # the new sequence. The old row stays intact until commit.
        for j in range(n):
            order[j] = self._node(i).children[order[j]]
        self._node(i).children = order^
        self._reindex(i)

    def erase(mut self, position: SlotKey) raises PropertyError -> Int:
        """Erase a live nonroot subtree. Return the number of removed nodes.

        Invalidate just its positions. Expected O(siblings+removed)
        time and scratch for bounded names, including reindexing.
        """
        var i = self._index(position)
        if i == 0:
            raise PropertyError.erase_root
        var p = self._node(i).parent
        ref siblings = self._node(p).children
        var k = 0
        while siblings[k] != i:
            k += 1
        _ = siblings.pop(k)
        self._reindex(p)
        return self._release_subtrees([i])

    def erase_children(
        mut self, parent: SlotKey, name: StringSpan
    ) raises PropertyError -> Int:
        """Remove matching child subtrees and count only their roots.

        Validate the parent before changes. A miss returns zero.
        Keep all surviving positions in order. Expected linear cost
        in sibling and removed counts plus name bytes. See F383.
        """
        var i = self._index(parent)
        var removed = List[Int]()
        var kept = 0
        for offset in range(len(self._node(i).children)):
            var j = self._node(i).children[offset]
            if self._node(j).key == name:
                removed.append(j)
            else:
                if kept != offset:
                    self._node(i).children[kept] = j
                kept += 1
        var count = len(removed)
        if count:
            self._node(i).children.resize(kept, 0)
            self._reindex(i)
            _ = self._release_subtrees(removed^)
        return count

    def _release_subtrees(mut self, var stack: List[Int]) -> Int:
        # Stack roots are disjoint and no live parent still names them.
        var removed = 0
        while stack:
            var item = self._arena._remove_at(stack.pop())
            for j in item.children:
                stack.append(j)
            removed += 1
        return removed

    def _walk(self, path: PropertyPath) -> Int:
        var i = 0
        for part in path._parts:
            i = self._first(i, part)
            if i < 0:
                break
        return i

    def resolve(self, path: PropertyPath) -> Optional[SlotKey]:
        """Follow first matches from the root, returning None on a miss.

        No backtracking. Empty selects root. Sum of find costs, O(1) scratch.
        """
        var i = self._walk(path)
        if i < 0:
            return None
        return self._arena._key(i)

    def get(self, path: PropertyPath) -> Optional[String]:
        """Resolve and copy the data in lookup time plus O(1+value bytes)."""
        var i = self._walk(path)
        if i < 0:
            return None
        return self._node(i).value.copy()

    def _ensure(mut self, path: PropertyPath, n: Int) -> Int:
        var i = 0
        for j in range(n):
            ref name = path._parts[j]
            var next = self._first(i, name)
            if next < 0:
                next = self._append(
                    i, name.copy(), String(), PropertyKind.automatic
                )
            i = next
        return i

    def put(mut self, path: PropertyPath, var value: String) -> SlotKey:
        """Set data on the first path, creating missing components.

        Empty updates root. Sum of lookup and append costs plus copied bytes.
        Preserve existing children, hints and all positions.
        """
        var i = self._ensure(path, len(path))
        self._node(i).value = value^
        return self._arena._key(i)

    def add(
        mut self, path: PropertyPath, var value: String
    ) raises PropertyError -> SlotKey:
        """Append another leaf. Reject the empty path before mutation.

        Create missing ancestors as in put, with the same costs.
        """
        if not len(path):
            raise PropertyError.invalid_path
        var last = len(path) - 1
        var i = self._ensure(path, last)
        var j = self._append(
            i, path._parts[last].copy(), value^, PropertyKind.automatic
        )
        return self._arena._key(j)
