"""Compile-time sized vector access over borrowed fixed arrays."""

from std.collections import Array, Span


trait VectorRead:
    """Fixed positive dimension and O(1) checked coordinate access plus copy cost.

    Coordinates have value-copy semantics. Implementations must leave the
    vector unchanged on a read, and reject indices outside [0,dimension).
    """

    comptime Element: Copyable & Deinitable
    comptime dimension: Int

    def read(self, index: Int) raises -> Self.Element:
        ...


struct FixedVectorView[
    mut: Bool,
    //,
    T: Copyable & Deinitable,
    size: Int,
    origin: Origin[mut=mut],
](ImplicitlyCopyable, Sized, VectorRead):
    """Borrow a fixed Array without copying its elements.

    The dimension is part of the type. Copies alias storage and preserve
    origin/mutability. Keep the array alive and stable while using the view.
    """

    comptime Element = Self.T
    comptime dimension = Self.size

    var _data: Span[Self.T, Self.origin]

    def __init__(out self, ref[Self.origin] array: Array[Self.T, Self.size]):
        """Borrow a positive-size fixed array in O(1) time and space."""
        comptime assert Self.size > 0
        self._data = Span(array)

    def __len__(self) -> Int:
        """Return the static size in O(1)."""
        return Self.size

    def __getitem__(
        self, index: Int
    ) raises -> ref[Self.origin] Self.T __accesses(none Self.origin):
        """Borrow a coordinate, writable when the backing array is mutable."""
        if index < 0 or index >= Self.size:
            raise Error("vector coordinate out of bounds")
        return self._data[index]

    def read(self, index: Int) raises -> Self.T:
        """Copy a coordinate in O(1) access plus copy cost, or raise on invalid index.
        """
        return self[index].copy()


def vector_array[
    V: VectorRead
](view: V) raises -> Array[V.Element, V.dimension]:
    """Make an independent fixed-size copy using any conforming vector.

    O(dimension) coordinate reads/copies and storage. Propagate read errors.
    """
    comptime assert V.dimension > 0
    return Array[V.Element, V.dimension](
        fill_with=lambda (i: Int) raises {imm view}: view.read(i)
    )


def swizzle[
    V: VectorRead, //, *indices: Int
](source: V,) raises -> Array[V.Element, len(indices)]:
    """Copy coordinates in the requested compile-time order into an array.

    Repeated indices are allowed. Require a positive result dimension and
    indices in [0, V.dimension). O(k) reads/copies and storage for k indices.
    Propagate source errors without modifying the source.
    """
    comptime assert len(indices) > 0
    comptime for i in range(len(indices)):
        comptime assert 0 <= indices[i] < V.dimension
    return Array[V.Element, len(indices)](
        fill_with=lambda (i: Int) raises {imm source}: source.read(indices[i])
    )


def assign_swizzle[
    T: Copyable & Deinitable,
    n: Int,
    origin: Origin[mut=True],
    V: VectorRead,
    //,
    *indices: Int,
](destination: FixedVectorView[T, n, origin], source: V) raises:
    """Replace a mutable vector from a distinct source permutation.

    Require matching element types and exactly n valid source indices.
    Materialize all source coordinates before writing to any destination
    cell. Use the single-argument overload for in-place permutations.
    O(n) reads/copies and replacements, O(n) temporary storage.
    A read failure leaves the destination unchanged.
    """
    comptime assert len(indices) == n
    comptime assert V.Element == T
    var selected = swizzle[*indices](source)
    for i in range(n):
        destination[i] = rebind[T](selected[i]).copy()


def assign_swizzle[
    T: Copyable & Deinitable,
    n: Int,
    origin: Origin[mut=True],
    //,
    *indices: Int,
](destination: FixedVectorView[T, n, origin]) raises:
    """Permute a vector in place, including repeated source coordinates.

    Materialize all n selected coordinates before writing. O(n) reads/copies
    and replacements, O(n) temporary storage. Invalid indices or a mismatched
    selection length fail compilation.
    """
    comptime assert len(indices) == n
    var selected = swizzle[*indices](destination)
    for i in range(n):
        destination[i] = selected[i].copy()
