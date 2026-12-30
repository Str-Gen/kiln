"""An owning record store with hashed and ordered views."""

from std.builtin._enum import __TupleLike
from std.builtin.variadics import TypeList
from std.iter import StopIteration
from std.sys import size_of
from .hash_map import HashMap, _default_hash
from .hash_set import HashSet
from .red_black_tree import RedBlackTree, _Link


trait IndexedRecord(Deinitable, Movable):
    """Provide pure projections stable for the lifetime of a stored record.

    Equal primary keys must have equal hashes. The secondary order must
    be a strict weak ordering. Key copies must preserve these relations.
    """

    comptime Primary: Copyable & Deinitable & Equatable & Hashable
    comptime Secondary: Copyable & Deinitable & Comparable

    def primary_key(self) -> Self.Primary:
        """Return the owned unique key without modifying the record."""
        ...

    def secondary_key(self) -> Self.Secondary:
        """Return the owned range key without modifying the record."""
        ...


@fieldwise_init
struct _Row[T: IndexedRecord](Movable):
    var record: Self.T
    var ticket: UInt64


@fieldwise_init
struct _Order[S: Copyable & Deinitable & Comparable](
    Comparable, Copyable, Movable
):
    var key: Self.S
    var ticket: UInt64
    var position: Int

    def __lt__(self, other: Self) -> Bool:
        if self.key < other.key:
            return True
        if other.key < self.key:
            return False
        return self.ticket < other.ticket

    def __eq__(self, other: Self) -> Bool:
        return not (self < other) and not (other < self)


@fieldwise_init
struct _OrderedRange[T: IndexedRecord, rows: ImmOrigin, tree: ImmOrigin](
    Copyable, Movable
):
    var _rows: ImmSpan[_Row[Self.T], Self.rows]
    var _tree: Pointer[RedBlackTree[_Order[Self.T.Secondary]], Self.tree]
    var _current: _Link
    var _end: _Link

    def __iter__(self) -> Self:
        return self.copy()

    def __next__(mut self) raises StopIteration -> ref[Self.rows] Self.T:
        if self._current == self._end:
            raise StopIteration()
        # The cursor borrows both owners. Links stay live, in the same
        # order, and positions keep naming the same records until it dies.
        var position = self._tree[]._node(self._current)[].key.position
        self._current = self._tree[]._successor(self._current)
        return self._rows[position].record


struct MultiIndex[
    T: IndexedRecord,
    hash_key: def(T.Primary) thin -> UInt64 = _default_hash[T.Primary],
](Movable, Sized):
    """Own one copy of each live record and index it in two ways.

    Tickets break secondary ties in original insertion order. Finish
    using all borrows before mutation, transfer or destruction. O(n+1)
    storage. Costs assume constant-time key and record operations and a
    well-distributed hash. See docs/multi-index.md for adversarial bounds.
    """

    comptime _OrderKey = _Order[Self.T.Secondary]

    var _rows: List[_Row[Self.T]]
    var _primary: HashMap[Self.T.Primary, Int, Self.hash_key]
    var _ordered: RedBlackTree[Self._OrderKey]
    var _next: UInt64

    def __init__(out self):
        """Construct an empty store in O(1)."""
        self._rows = List[_Row[Self.T]]()
        self._primary = HashMap[Self.T.Primary, Int, Self.hash_key]()
        self._ordered = RedBlackTree[Self._OrderKey]()
        self._next = 0

    def __len__(self) -> Int:
        """Count live records in O(1), zero when empty."""
        return len(self._rows)

    def __contains__(self, key: Self.T.Primary) -> Bool:
        """Test the primary key in expected O(1), False on empty."""
        return key in self._primary

    def __getitem__(
        self, key: Self.T.Primary
    ) raises -> ref[self._rows[0].record] Self.T:
        """Borrow read-only in expected O(1). Missing keys raise."""
        guard case .some(position) = self._primary.get(key) else:
            raise Error("primary key not found")
        return self._rows[position].record

    def _partition(self, skip: Some[def(Self.T.Secondary) -> Bool]) -> _Link:
        # All matching records are consecutive in secondary order. Return
        # the first node after the (possibly empty) skipped prefix.
        var current = self._ordered._root
        var result: _Link = None
        while current:
            var node = self._ordered._node(current)
            if skip(node[].key.key):
                current = node[].right
            else:
                result = current
                current = node[].left
        return result

    def _bound[upper: Bool](self, key: Self.T.Secondary) -> _Link:
        def skip(current: Self.T.Secondary) {key} -> Bool:
            comptime if upper:
                return not key < current
            else:
                return current < key

        return self._partition(skip)

    def _view(
        self, first: _Link, end: _Link
    ) -> _OrderedRange[
        Self.T, origin_of(self._rows[0]), origin_of(self._ordered)
    ]:
        return _OrderedRange[
            Self.T, origin_of(self._rows[0]), origin_of(self._ordered)
        ](self._rows[:], Pointer(to=self._ordered), first, end)

    def equal_range(
        self, key: Self.T.Secondary
    ) -> _OrderedRange[
        Self.T, origin_of(self._rows[0]), origin_of(self._ordered)
    ]:
        """Borrow all secondary order ties, oldest ticket first.

        Empty for missing keys. O(1+log(n+1)+k) for k matches, O(1)
        scratch. End all uses before mutating, moving or dropping self.
        """
        return self._view(self._bound[False](key), self._bound[True](key))

    def ordered(
        self,
    ) -> _OrderedRange[
        Self.T, origin_of(self._rows[0]), origin_of(self._ordered)
    ]:
        """Borrow the full secondary view, breaking ties by original ticket.

        O(1+log(n+1)) setup, O(1+n) traversal, O(1) scratch. Empty
        for empty input. End all uses before mutation, move or drop.
        """
        var first = self._ordered._root
        while self._ordered._child(first, False):
            first = self._ordered._child(first, False)
        return self._view(first, None)

    def _prefix_bound[
        upper: Bool, *Fields: Comparable & Deinitable
    ](self, parts: Tuple[*Fields]) -> _Link where conforms_to(
        Self.T.Secondary, __TupleLike
    ):
        def skip(full: Self.T.Secondary) {parts} -> Bool:
            comptime for i in range(Fields.length):
                comptime assert (
                    type_of(full[i]) == Fields[i]
                ), "prefix field types must match"
                ref field = rebind[Fields[i]](full[i])
                if field < parts[i]:
                    return True
                if parts[i] < field:
                    return False
            return upper

        return self._partition(skip)

    def prefix[
        *Fields: Comparable & Deinitable
    ](self, parts: Tuple[*Fields]) -> _OrderedRange[
        Self.T, origin_of(self._rows[0]), origin_of(self._ordered)
    ] where conforms_to(Self.T.Secondary, __TupleLike):
        """Borrow the group beginning with exactly these tuple fields.

        Use matching leading types. No fields selects all. Omit any
        suffix. O(1+p log(n+1)+k) work for p fields and k hits, O(1)
        scratch. End all uses before mutation, move or drop.
        """
        # Do not instantiate __getitem_param__ beyond the end of the tuple.
        comptime Keys = TypeList[
            Trait=AnyType, Self.T.Secondary.__element_types
        ]
        comptime if Fields.length > Keys.length:
            comptime assert False, "prefix longer than secondary key"
        elif Fields.length == 0:
            return self.ordered()
        else:
            return self._view(
                self._prefix_bound[False](parts),
                self._prefix_bound[True](parts),
            )

    def range(
        self, lo: Self.T.Secondary, hi: Self.T.Secondary
    ) -> _OrderedRange[
        Self.T, origin_of(self._rows[0]), origin_of(self._ordered)
    ]:
        """Borrow [lo, hi) in order, empty if lo >= hi or no matches.

        Two O(log(n+1)) descents and successor traversal give O(log(n+1)
        + k + 1) total time and O(1) scratch for k results.
        """
        var first: _Link = None
        var end: _Link = None
        if lo < hi:
            first = self._bound[False](lo)
            end = self._bound[False](hi)
        return self._view(first, end)

    def insert(mut self, var record: Self.T) raises -> Bool:
        """Consume record. Duplicate returns False. Capacity errors raise.

        Failures leave contents unchanged. Expected amortized O(log(n+2)).
        """
        var key = record.primary_key()
        var position = len(self)
        comptime MAX_ROWS = ((1 << (size_of[Int]() * 8 - 1)) - 1) // size_of[
            _Row[Self.T]
        ]()
        if self._next == ~UInt64(0) or (
            position == self._rows.capacity() and position > MAX_ROWS // 2
        ):
            if key in self._primary:
                return False
            raise Error("MultiIndex capacity exhausted")
        # Hash growth is the last operation capable of reporting failure.
        if not self._primary._insert[False](key^, position):
            return False
        _ = self._ordered.insert(
            Self._OrderKey(record.secondary_key(), self._next, position)
        )
        self._rows.append(_Row[Self.T](record^, self._next))
        self._next += 1
        return True

    def replace(
        mut self, key: Self.T.Primary, var record: Self.T
    ) raises -> Bool:
        """Consume record, retaining the target's ticket on success.

        Missing or conflicting keys return False. Capacity errors raise.
        Failures preserve all rows. Expected amortized O(log(n+2)).
        """
        guard case .some(position) = self._primary.get(key) else:
            return False
        return self._replace_at(position, key, record^)

    def modify(
        mut self, key: Self.T.Primary, change: Some[def(mut Self.T) raises]
    ) raises -> Bool where conforms_to(Self.T, Copyable):
        """Edit an independent copy once and retain the original ticket.

        Missing (no callback) or conflicting keys return False. Callback
        and capacity errors propagate. Failure preserves the store.
        End all borrows first. No shared mutations or reentrant access.
        Expected amortized O(log(n+2)) plus one copy and change on a hit.
        """
        guard case .some(position) = self._primary.get(key) else:
            return False
        var candidate = self._rows[position].record.copy()
        change(candidate)
        return self._replace_at(position, key, candidate^)

    def modify(
        mut self,
        key: Self.T.Primary,
        change: Some[def(mut Self.T) raises],
        *,
        rollback: Some[def(mut Self.T)],
    ) raises -> Bool:
        """Edit a live row, retaining its ticket. No record copy.

        Missing returns False without callbacks. On a conflict, change
        error or capacity error, rollback must undo even partial edits.
        Return False on conflict and propagate errors. A failed key
        restoration erases the row and raises a rollback error.
        End all borrows first. No reentry. Keep projected keys stable.
        Expected amortized O(log(n+2)) plus at most one call to each.
        """
        guard case .some(position) = self._primary.get(key) else:
            return False
        var old = self._rows[position].record.secondary_key()
        var ok: Bool
        try:
            change(self._rows[position].record)
            var new_key = self._rows[position].record.primary_key()
            ok = self._rekey(position, key, new_key^)
        except e:
            self._restore(position, key, old^, rollback)
            raise e^
        if not ok:
            self._restore(position, key, old^, rollback)
            return False
        var new = self._rows[position].record.secondary_key()
        self._reorder(position, old^, new^)
        return True

    def _restore(
        mut self,
        position: Int,
        key: Self.T.Primary,
        var old: Self.T.Secondary,
        rollback: Some[def(mut Self.T)],
    ) raises:
        ref row = self._rows[position].record
        rollback(row)
        var restored = row.secondary_key()
        if row.primary_key() != key or old < restored or restored < old:
            # The original bindings are still live. The current record's
            # projections could point to a different row or no row at all.
            self._erase_at(position, key, old^)
            raise Error("MultiIndex rollback failed to restore keys")

    def _replace_at(
        mut self, position: Int, key: Self.T.Primary, var record: Self.T
    ) raises -> Bool:
        if not self._rekey(position, key, record.primary_key()):
            return False
        var old = self._rows[position].record.secondary_key()
        self._reorder(position, old^, record.secondary_key())
        self._rows[position].record = record^
        return True

    def _rekey(
        mut self,
        position: Int,
        key: Self.T.Primary,
        var new_key: Self.T.Primary,
    ) raises -> Bool:
        if new_key != key:
            # Install first so a checked growth failure preserves the old key.
            if not self._primary._insert[False](new_key^, position):
                return False
            _ = self._primary.remove(key)
        return True

    def _reorder(
        mut self,
        position: Int,
        var old: Self.T.Secondary,
        var new: Self.T.Secondary,
    ):
        if old < new or new < old:
            var ticket = self._rows[position].ticket
            _ = self._ordered.remove(Self._OrderKey(old^, ticket, position))
            _ = self._ordered.insert(Self._OrderKey(new^, ticket, position))

    def replace_many(
        mut self, targets: List[Self.T.Primary], var records: List[Self.T]
    ) raises -> Bool:
        """Replace distinct original keys simultaneously, retaining tickets.

        Consume all proposed records. Unequal lengths raise. Missing or
        repeated targets and final key conflicts return False unchanged.
        Empty batches succeed. Expected amortized O(1+k log(n+2)) for
        k targets. See docs/blue1/bulk_replace.md for storage and bounds.
        """
        var k = len(targets)
        if k != len(records):
            raise Error("replacement count mismatch")
        if k > len(self):
            return False
        if not k:
            return True

        # Check all original bindings before interpreting destination keys.
        var positions = List[Int](capacity=k)
        var selected = HashSet[Self.T.Primary, Self.hash_key]()
        var incoming = HashSet[Self.T.Primary, Self.hash_key]()
        selected.reserve(k)
        incoming.reserve(k)
        for key in targets:
            guard case .some(position) = self._primary.get(key) else:
                return False
            if not selected.insert(key.copy()):
                return False
            positions.append(position)
        for j in range(k):
            var key = records[j].primary_key()
            if key in self._primary and key not in selected:
                return False
            if not incoming.insert(key^):
                return False

        # Remove every old binding first, freeing the full key cycle.
        for j in range(k):
            var position = positions[j]
            ref row = self._rows[position]
            _ = self._primary.remove(targets[j])
            _ = self._ordered.remove(
                Self._OrderKey(row.record.secondary_key(), row.ticket, position)
            )
        # The original n entries fit at half load, so insertion can clean
        # tombstones but cannot enter the checked capacity-growth path.
        while len(positions):
            var position = positions.pop()
            ref row = self._rows[position]
            row.record = records.pop()
            _ = self._primary._insert[False](row.record.primary_key(), position)
            _ = self._ordered.insert(
                Self._OrderKey(row.record.secondary_key(), row.ticket, position)
            )
        return True

    def erase(mut self, key: Self.T.Primary) -> Bool:
        """Destroy the matching row, returning False if absent.

        Expected amortized O(log(n+2)), including geometric compaction.
        """
        guard case .some(position) = self._primary.get(key) else:
            return False
        var old = self._rows[position].record.secondary_key()
        self._erase_at(position, key, old^)
        return True

    def _erase_at(
        mut self, position: Int, key: Self.T.Primary, var old: Self.T.Secondary
    ):
        _ = self._ordered.remove(
            Self._OrderKey(old^, self._rows[position].ticket, position)
        )
        _ = self._primary.remove(key)
        var last = self._rows.pop()
        if position < len(self):
            # Repair the moved row's two positions. Neither participates in
            # ordering. Look up the tree link AFTER deletion, which can move keys.
            self._primary._update_existing(last.record.primary_key(), position)
            var link = self._ordered._find(
                Self._OrderKey(
                    last.record.secondary_key(), last.ticket, position
                )
            )
            self._ordered._node(link)[].key.position = position
            self._rows[position] = last^
        self._compact()

    def _compact(mut self):
        var capacity = self._rows.capacity()
        if capacity > 4 and len(self) <= capacity // 4:
            var smaller = List[_Row[Self.T]](capacity=capacity // 2)
            smaller.extend(self._rows^)
            self._rows = smaller^
        self._primary._shrink_if_sparse()
