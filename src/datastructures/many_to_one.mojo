"""A relation with one unique side. See docs/blue1/many_to_one.md."""
from .multi_index import IndexedRecord, MultiIndex


@fieldwise_init
struct _Fence[R: Comparable & Copyable & Deinitable](
    Comparable, Copyable, Movable
):
    var key: Self.R
    var after: Bool

    def __lt__(self, b: Self) -> Bool:
        if self.key < b.key:
            return True
        if b.key < self.key:
            return False
        return not self.after and b.after

    def __eq__(self, b: Self) -> Bool:
        return not (self < b or b < self)


@fieldwise_init
struct _Pair[
    L: Hashable & Equatable & Copyable & Deinitable,
    R: Comparable & Copyable & Deinitable,
](IndexedRecord, Movable):
    comptime Primary = Self.L
    comptime Secondary = _Fence[Self.R]
    var left: Self.L
    var right: Self.R

    def primary_key(self) -> Self.L:
        return self.left.copy()

    def secondary_key(self) -> Self.Secondary:
        return Self.Secondary(self.right.copy(), False)


struct ManyToOne[
    L: Hashable & Equatable & Copyable & Deinitable,
    R: Comparable & Copyable & Deinitable,
](Movable, Sized):
    """Unique left lookup and ordered groups on the right."""

    comptime Pair = _Pair[Self.L, Self.R]
    var _rows: MultiIndex[Self.Pair]

    def __init__(out self):
        self._rows = MultiIndex[Self.Pair]()

    def __len__(self) -> Int:
        return len(self._rows)

    def insert(mut self, var left: Self.L, var right: Self.R) raises -> Bool:
        return self._rows.insert(Self.Pair(left^, right^))

    def replace(
        mut self, old: Self.L, var left: Self.L, var right: Self.R
    ) raises -> Bool:
        return self._rows.replace(old, Self.Pair(left^, right^))

    def remove(mut self, left: Self.L) -> Bool:
        return self._rows.erase(left)

    def right(self, left: Self.L) raises -> Self.R:
        return self._rows[left].right.copy()

    def lefts(self, right: Self.R) -> List[Self.L]:
        # A synthetic upper fence follows every equivalent key, even at max.
        var lo = _Fence[Self.R](right.copy(), False)
        var hi = _Fence[Self.R](right.copy(), True)
        var result = List[Self.L]()
        for row in self._rows.range(lo, hi):
            result.append(row.left.copy())
        return result^
