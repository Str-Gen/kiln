"""Owned fixed-rank arrays with a checked row-major layout."""

from std.collections import Array, Span
from ._array_layout import ArrayError, _ArrayLayout, _element_limit
from .tensor_view import TensorView


struct MultiArray[T: Movable & Deinitable, rank: Int](
    Copyable where conforms_to(T, Copyable), Movable, Sized
):
    """Own a row-major rectangular array of positive compile-time rank.

    Shapes are dynamic. An empty axis gives zero cells and no padding.
    Each nonempty innermost row includes any requested padding at its
    end. Copying copies all storage including padding. Moving transfers
    storage and O(rank) metadata. End borrows before moving or replacing
    the array. See docs/multi-array.md.
    """

    var _layout: _ArrayLayout[Self.rank]
    var _data: List[Self.T]

    def __init__(
        out self,
        shape: Array[Int, Self.rank],
        *,
        fill: Self.T,
        padding: Int = 0,
    ) raises ArrayError where conforms_to(Self.T, Copyable):
        """Allocate and copy fill to all s physical cells in O(rank+s).

        Require nonnegative dimensions and padding, with a physical
        element and byte count representable by Int. Use O(rank+s) space.
        """
        self._layout = _ArrayLayout[Self.rank](
            shape, padding, _element_limit[Self.T]()
        )
        self._data = List[Self.T](
            length=self._layout.storage_count(padding), fill=fill
        )

    def __init__(
        out self,
        shape: Array[Int, Self.rank],
        var storage: List[Self.T],
        *,
        padding: Int = 0,
    ) raises ArrayError:
        """Consume an exactly sized padded list, including on failure.

        Same shape limits as fill. Transfer its allocation without
        copying cells, in O(rank) time on success. A rejected list
        costs O(len(storage)) to destroy.
        """
        self._layout = _ArrayLayout[Self.rank](
            shape, padding, _element_limit[Self.T]()
        )
        if len(storage) != self._layout.storage_count(padding):
            raise ArrayError.storage_bounds
        self._data = storage^

    def __len__(self) -> Int:
        """Count logical elements in O(1), excluding padding."""
        return self._layout.count

    def extent(self, axis: Int) raises ArrayError -> Int:
        """Return the size of one zero-based axis in O(1). Reject invalid axes.
        """
        return self._layout.extent(axis)

    def offset(self, point: Array[Int, Self.rank]) raises ArrayError -> Int:
        """Check each zero-based axis and return a physical index in O(rank).

        Every coordinate of an empty array fails. No mutation.
        """
        return self._layout.offset(point)

    def offsets[
        width: SIMDLength, //
    ](
        self, points: Array[SIMD[.int, width], Self.rank]
    ) raises ArrayError -> SIMD[.int, width]:
        """Map one point per lane, with one SIMD vector per axis.

        Width 1, 2, 4, 8 or 16. Reject the entire group for any invalid
        coordinate or empty axis. O(rank*width) scalar work, no allocation.
        """
        return self._layout.offsets(points)

    def __getitem__(
        ref self, point: Array[Int, Self.rank]
    ) raises ArrayError -> ref[self._data[0]] Self.T:
        """Borrow a cell under offset's checks in O(rank). Mutable on mut owners.
        """
        return self._data[self.offset(point)]

    def __getitem__(
        ref self, *indices: Int
    ) raises ArrayError -> ref[self._data[0]] Self.T:
        """Borrow as for an array of indices. Require exactly rank indices."""
        if len(indices) != Self.rank:
            raise ArrayError.invalid_shape
        var p = Array[Int, Self.rank](fill=0)
        for i in range(Self.rank):
            p[i] = indices[i]
        return self._data[self.offset(p)]

    def storage(ref self) -> Span[Self.T, origin_of(self._data[0])]:
        """Borrow all physical storage in O(1), including any padding.

        Return an empty span for an empty shape. Writes on a mutable
        owner are visible through all aliases.
        """
        return Span(self._data)

    def view(
        ref self,
    ) -> TensorView[Self.T, Self.rank, origin_of(self._data[0])]:
        """Borrow all logical cells in O(rank), preserving owner mutability.

        The view aliases storage, even for empty arrays. End the borrow
        before replacing or moving the owner.
        """
        return TensorView[Self.T, Self.rank, _](
            self.storage(), _validated=self._layout
        )
