"""Fixed-rank borrowed tensor coordinates with signed axis labels."""

from std.collections import Array, Span
from ._array_layout import ArrayError, _ArrayLayout
from .tensor_view import TensorView


def _check_bases[
    r: Int
](layout: _ArrayLayout[r], bases: Array[Int, r]) raises ArrayError:
    for i in range(r):
        var n = layout.shape[i]
        if n > 0 and bases[i] > Int.max - (n - 1):
            raise ArrayError.invalid_shape


struct IndexedTensorView[
    mut: Bool, //, T: AnyType, rank: Int, origin: Origin[mut=mut]
](Copyable, Movable, Sized):
    """Borrow a tensor with an independent lower bound on each axis.

    Copies and derived views use O(rank) metadata and no element
    copies. They alias the original span with the same mutability and
    lifetime. Keep its storage stable throughout all borrows. See
    docs/indexed-tensor.md.
    """

    var _data: Span[Self.T, Self.origin]
    var _layout: _ArrayLayout[Self.rank]
    var _bases: Array[Int, Self.rank]

    def __init__(
        out self,
        view: TensorView[Self.T, Self.rank, Self.origin],
        bases: Array[Int, Self.rank],
    ) raises ArrayError __accesses(none Self.origin):
        """Relabel the axes in O(rank) time. Preserve all physical addresses.

        Reject a nonempty axis whose last label would exceed Int.max,
        even if the tensor has zero elements. Empty axes accept any base.
        """
        _check_bases(view._layout, bases)
        self = Self(view._data, bases, _validated=view._layout)

    def __init__(
        out self,
        data: Span[Self.T, Self.origin],
        bases: Array[Int, Self.rank],
        *,
        _validated: _ArrayLayout[Self.rank],
    ) __accesses(none Self.origin):
        self._data = data
        self._layout = _validated.copy()
        self._bases = bases.copy()

    def __len__(self) -> Int __accesses(none Self.origin):
        """Return the logical element count in O(1), zero for any empty axis."""
        return self._layout.count

    def extent(
        self, axis: Int
    ) raises ArrayError -> Int __accesses(none Self.origin):
        """Return an axis size in O(1). Require 0 <= axis < rank."""
        return self._layout.extent(axis)

    def base(
        self, axis: Int
    ) raises ArrayError -> Int __accesses(none Self.origin):
        """Return the lower label even on empty axes. Same checks as extent."""
        if axis < 0 or axis >= Self.rank:
            raise ArrayError.index_out_of_bounds
        return self._bases[axis]

    def reindexed(
        self, bases: Array[Int, Self.rank]
    ) raises ArrayError -> Self __accesses(none Self.origin):
        """Return an alias with replacement bases. Same checks and cost as init.
        """
        _check_bases(self._layout, bases)
        return Self(self._data, bases, _validated=self._layout)

    def zero_based(
        self,
    ) -> TensorView[Self.T, Self.rank, Self.origin] __accesses(
        none Self.origin
    ):
        """Return a zero-based alias in O(rank), including for empty shapes."""
        return TensorView(self._data, _validated=self._layout)

    @inline(.always)
    def _relative(
        self, axis: Int, label: Int
    ) raises ArrayError -> Int __accesses(none Self.origin):
        var first = self._bases[axis]
        var n = self._layout.shape[axis]
        if n == 0 or label < first or label > first + (n - 1):
            raise ArrayError.index_out_of_bounds
        return label - first

    @inline(.always)
    def offset(
        self, point: Array[Int, Self.rank]
    ) raises ArrayError -> Int __accesses(none Self.origin):
        """Return the absolute index in the original span in O(rank).

        Reject labels outside any axis, including all points on empty views.
        """
        var index = self._layout.base
        for i in range(Self.rank):
            index += self._relative(i, point[i]) * self._layout.step[i]
        return index

    def offsets[
        width: SIMDLength, //
    ](
        self, points: Array[SIMD[.int, width], Self.rank]
    ) raises ArrayError -> SIMD[.int, width] __accesses(none Self.origin):
        """Map one point per lane. Reject the entire group on any bad label.

        Support widths 1, 2, 4, 8 and 16. O(rank * width) scalar work.
        """
        comptime assert Int(width) in (1, 2, 4, 8, 16), "invalid index width"
        if self._layout.count == 0:
            raise ArrayError.index_out_of_bounds
        var index = SIMD[.int, width](self._layout.base)
        for i in range(Self.rank):
            var first = self._bases[i]
            var last = first + (self._layout.shape[i] - 1)
            var p = points[i]
            if (p.lt(first) | p.gt(last)).reduce_or():
                raise ArrayError.index_out_of_bounds
            index += (p - first) * self._layout.step[i]
        return index

    def __getitem__(
        self, point: Array[Int, Self.rank]
    ) raises ArrayError -> ref[Self.origin] Self.T __accesses(none Self.origin):
        """Borrow a cell with offset's checks and O(rank) work."""
        return self._data[self.offset(point)]

    def __getitem__(
        self, *indices: Int
    ) raises ArrayError -> ref[Self.origin] Self.T __accesses(none Self.origin):
        """Borrow a checked cell as above. Require exactly rank labels."""
        if len(indices) != Self.rank:
            raise ArrayError.invalid_shape
        var point = Array[Int, Self.rank](fill=0)
        for i in range(Self.rank):
            point[i] = indices[i]
        return self._data[self.offset(point)]

    def stride(
        self, axis: Int
    ) raises ArrayError -> Int __accesses(none Self.origin):
        """Return the signed element step, or zero without adjacent cells.

        O(1). Require 0 <= axis < rank even for an empty view.
        """
        var n = self._layout.extent(axis)
        return self._layout.step[axis] if self._layout.count and n > 1 else 0

    def reversed(
        self, axis: Int
    ) raises ArrayError -> Self __accesses(none Self.origin):
        """Reverse the selected axis without moving elements in O(rank).

        Preserve all labels and extents. Require 0 <= axis < rank.
        Empty and singleton axes are unchanged.
        """
        var step = self.stride(axis)
        var v = self._layout.copy()
        if step:
            # First and last are both live. Their displacement fits Int.
            v.base += (v.shape[axis] - 1) * step
            v.step[axis] = -step
        return Self(self._data, self._bases, _validated=v)

    def slice(
        self,
        start: Array[Int, Self.rank],
        counts: Array[Int, Self.rank],
        steps: Array[Int, Self.rank],
    ) raises ArrayError -> Self __accesses(none Self.origin):
        """Borrow a zero-based subarray in O(rank) time and metadata.

        Select start + j*steps for 0 <= j < counts on each axis.
        Require valid labels, nonnegative counts and nonzero steps.
        Zero counts allow a start through the exclusive upper endpoint.
        Validate all axes even for an empty result.
        """
        var v = self._layout.sliced[True](self._bases, start, counts, steps)
        return Self(self._data, Array[Int, Self.rank](fill=0), _validated=v)

    def fixed(
        self, axis: Int, label: Int
    ) raises ArrayError -> IndexedTensorView[
        Self.T, Self.rank - 1, Self.origin
    ] where (Self.rank > 1) __accesses(none Self.origin):
        """Borrow a view with one fewer axis by fixing a valid label.

        Preserve the other labels in order. An empty axis cannot be
        fixed. Other empty axes remain empty. O(rank) time and metadata.
        """
        var n = self._layout.extent(axis)
        var p = self._relative(axis, label)
        comptime r = Self.rank - 1
        var bases = Array[Int, r](fill=0)
        var shape = Array[Int, r](fill=0)
        var steps = Array[Int, r](fill=0)
        for i in range(r):
            var j = i if i < axis else i + 1
            bases[i] = self._bases[j]
            shape[i] = self._layout.shape[j]
            steps[i] = self._layout.step[j]
        var offset = self._layout.base
        if self._layout.count:
            offset += p * self._layout.step[axis]
        var v = _ArrayLayout[r](shape^, steps^, self._layout.count // n, offset)
        return IndexedTensorView[Self.T, r, Self.origin](
            self._data, bases, _validated=v
        )
