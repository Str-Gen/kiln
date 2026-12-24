"""Origin-tracked slices and permutations of fixed-rank arrays."""

from std.collections import Array, Span
from std.math import iota
from ._array_layout import ArrayError, _ArrayLayout, _element_limit
from .dense_matrix import MatrixError, MatrixView


struct TensorView[
    mut: Bool, //, T: AnyType, rank: Int, origin: Origin[mut=mut]
](Copyable, Movable, Sized):
    """Borrow a rectangular region with zero-based logical indices.

    Each cell has a distinct position in the backing span. Copies and
    derived views alias the source with the same mutability and lifetime.
    Keep storage alive and stable while borrowed. Copy O(rank) metadata
    without copying cells. See docs/multi-array.md.
    """

    var _data: Span[Self.T, Self.origin]
    var _layout: _ArrayLayout[Self.rank]

    def __init__(
        out self,
        data: Span[Self.T, Self.origin],
        shape: Array[Int, Self.rank],
        *,
        offset: Int = 0,
        padding: Int = 0,
    ) raises ArrayError:
        """Borrow in O(rank) time and space. Require a MultiArray layout.

        Start at offset in [0,len(data)] and fit all physical rows,
        including final padding. An empty shape needs no backing cells.
        """
        if offset < 0 or offset > len(data):
            raise ArrayError.storage_bounds
        self._layout = _ArrayLayout[Self.rank](
            shape, padding, _element_limit[Self.T]()
        )
        if self._layout.storage_count(padding) > len(data) - offset:
            raise ArrayError.storage_bounds
        self._layout.base = offset
        self._data = data

    def __init__(
        out self,
        data: Span[Self.T, Self.origin],
        *,
        _validated: _ArrayLayout[Self.rank],
    ) __accesses(none Self.origin):
        # Internal constructor for the owner's already validated layout.
        self._data = data
        self._layout = _validated.copy()

    def __len__(self) -> Int __accesses(none Self.origin):
        """Return the logical element count in O(1)."""
        return self._layout.count

    def extent(
        self, axis: Int
    ) raises ArrayError -> Int __accesses(none Self.origin):
        """Return one axis size in O(1). Reject axes outside [0,rank)."""
        return self._layout.extent(axis)

    def offset(
        self, point: Array[Int, Self.rank]
    ) raises ArrayError -> Int __accesses(none Self.origin):
        """Return the absolute index in the original span in O(rank).

        Reject any coordinate outside its axis, including all empty views.
        """
        return self._layout.offset(point)

    def offsets[
        width: SIMDLength, //
    ](
        self, points: Array[SIMD[.int, width], Self.rank]
    ) raises ArrayError -> SIMD[.int, width] __accesses(none Self.origin):
        """Map one point per lane as in MultiArray.offsets, including base.

        Reject any invalid point. O(rank*width) scalar work.
        """
        return self._layout.offsets(points)

    def __getitem__(
        self, point: Array[Int, Self.rank]
    ) raises ArrayError -> ref[Self.origin] Self.T __accesses(none Self.origin):
        """Borrow a cell under offset's checks in O(rank)."""
        return self._data[self.offset(point)]

    def __getitem__(
        self, *indices: Int
    ) raises ArrayError -> ref[Self.origin] Self.T __accesses(none Self.origin):
        """Borrow a checked cell as above. Require exactly rank indices."""
        if len(indices) != Self.rank:
            raise ArrayError.invalid_shape
        var p = Array[Int, Self.rank](fill=0)
        for i in range(Self.rank):
            p[i] = indices[i]
        return self._data[self.offset(p)]

    def permuted(
        self, axes: Array[Int, Self.rank]
    ) raises ArrayError -> Self __accesses(none Self.origin):
        """Return a view whose ith axis is the original axes[i].

        Require a bijection of [0,rank), including on empty views.
        O(rank) time and storage. No element access or mutation.
        """
        var used = Array[Bool, Self.rank](fill=False)
        var v = self._layout.copy()
        for i in range(Self.rank):
            var j = axes[i]
            if j < 0 or j >= Self.rank or used[j]:
                raise ArrayError.invalid_permutation
            used[j] = True
            v.shape[i] = self._layout.shape[j]
            v.step[i] = self._layout.step[j]
        return Self(self._data, _validated=v)

    def slice(
        self,
        start: Array[Int, Self.rank],
        counts: Array[Int, Self.rank],
        steps: Array[Int, Self.rank],
    ) raises ArrayError -> Self __accesses(none Self.origin):
        """Select start+i*steps for 0<=i<counts independently on each axis.

        Require positive steps and nonnegative counts. Validate even
        for empty results. An empty axis permits a start through its
        endpoint. O(rank) time and storage, no cell reads or writes.
        """
        var empty = False
        for i in range(Self.rank):
            var n = self._layout.shape[i]
            if steps[i] <= 0:
                raise ArrayError.invalid_step
            if counts[i] < 0:
                raise ArrayError.invalid_shape
            if start[i] < 0 or start[i] > n:
                raise ArrayError.index_out_of_bounds
            if counts[i] == 0:
                empty = True
            elif (
                start[i] == n or counts[i] - 1 > (n - 1 - start[i]) // steps[i]
            ):
                raise ArrayError.index_out_of_bounds
        var v = self._layout.copy()
        v.count = 0 if empty else 1
        for i in range(Self.rank):
            v.shape[i] = counts[i]
            v.count *= counts[i]
            if not empty:
                v.base += start[i] * self._layout.step[i]
            # For two live cells the new step is their representable
            # address difference. Never multiply unused strides.
            v.step[i] = (
                self._layout.step[i] * steps[i] if not empty
                and counts[i] > 1 else 0
            )
        return Self(self._data, _validated=v)

    def matrix(
        self,
    ) raises MatrixError -> MatrixView[Self.T, Self.origin]:
        """Borrow a rank-two region for dense or sparse products in O(1).

        Preserve empty axes, strides and aliases. Uses MatrixView checks.
        """
        comptime assert Self.rank == 2, "matrix requires rank two"
        return MatrixView(
            self._data,
            self._layout.shape[0],
            self._layout.shape[1],
            offset=self._layout.base,
            row_stride=self._layout.step[0],
            col_stride=self._layout.step[1],
        )


def pack_tensor[
    dtype: DType, rank: Int, //, width: Int = 1
](view: TensorView[Scalar[dtype], rank, _]) -> List[Scalar[dtype]] __accesses(
    imm view.origin
):
    """Copy scalar cells to a dense row-major list in logical order.

    Support widths 1, 2, 4, 8 and 16. An empty view gives an empty
    list. No source mutation. For n elements and r outer row visits,
    O(n+(r+1)*rank) work, O(rank+width) scratch and n output cells.
    """
    comptime assert width in (1, 2, 4, 8, 16), "invalid tensor width"
    var n = view._layout.count
    if n == 0:
        return List[Scalar[dtype]]()
    var layout = view._layout.copy()
    var last = rank - 1
    while last > 0 and layout.shape[last] == 1:
        last -= 1
    var run = layout.shape[last]
    var stride = layout.step[last]
    if stride == 1:
        while last > 0 and (
            layout.shape[last - 1] == 1 or layout.step[last - 1] == run
        ):
            last -= 1
            run *= layout.shape[last]

    # SAFETY: n is the product of the checked extents. Every row
    # initializes run consecutive fresh scalar cells with no early exit.
    var result = List[Scalar[dtype]](unsafe_uninit_length=n)
    var src = view._data.as_imm().unsafe_ptr()
    var dst = result.unsafe_ptr()
    var point = Array[Int, rank](fill=0)
    var pos = layout.base
    var written = 0
    while written < n:
        var j = 0
        comptime if width > 1:
            if stride == 1:
                while j <= run - width:
                    # SAFETY: a full contiguous group in a live row.
                    dst.unsafe_store[width=width](
                        written + j, src.unsafe_load[width=width](pos + j)
                    )
                    j += width
            elif run >= width:
                var lanes = iota[.int, width](Int(0)) * stride
                while j <= run - width:
                    # SAFETY: all lanes are valid logical coordinates,
                    # so the strided addresses stay inside the span.
                    dst.unsafe_store[width=width](
                        written + j,
                        src.unsafe_gather[width=width](
                            lanes + (pos + j * stride)
                        ),
                    )
                    j += width
        while j < run:
            # SAFETY: a live source and an uninitialized scalar slot.
            dst.unsafe_store(written + j, view._data[pos + j * stride])
            j += 1
        written += run
        if written < n:
            for i in range(last - 1, -1, -1):
                if point[i] + 1 < layout.shape[i]:
                    point[i] += 1
                    pos += layout.step[i]
                    break
                pos -= point[i] * layout.step[i]
                point[i] = 0
    return result^
