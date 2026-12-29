"""Canonical compressed vectors. See docs/sparse-vector.md."""

from std.collections import ImmSpan
from std.math import isfinite
from std.sys import size_of
from ._exact_products import _Bins, _Factor, _add_product, _round_products
from .bounds import lower_bound
from .csr_matmul import _emit
from .dense_matrix import MatrixError
from .sparse_matrix import CSRMatrix, _merge_supports, _sum_entries


trait _DotReduction:
    """Consume matched pairs left to right, using the same order at any width.
    """

    def add[
        width: Int
    ](mut self, a: SIMD[.float64, width], b: SIMD[.float64, width]):
        ...

    def finish(mut self) -> Float64:
        ...


@fieldwise_init
struct _ExactDot(_DotReduction):
    var bins: _Bins

    def add[
        width: Int
    ](mut self, a: SIMD[.float64, width], b: SIMD[.float64, width]):
        for lane in range(width):
            _add_product(self.bins, _Factor(a[lane]), _Factor(b[lane]), 1)

    def finish(mut self) -> Float64:
        return _round_products(self.bins)


@fieldwise_init
struct _OrderedDot(_DotReduction):
    var total: Float64

    def add[
        width: Int
    ](mut self, a: SIMD[.float64, width], b: SIMD[.float64, width]):
        var products = a * b
        comptime for lane in range(width):
            self.total += products[lane]

    def finish(mut self) -> Float64:
        return self.total


@fieldwise_init
struct SparseVectorEntry(ImplicitlyCopyable):
    """One zero-based index and binary64 weight, checked at assembly."""

    var index: Int
    var value: Float64


struct SparseVector(Copyable, Movable, Sized):
    """Own strictly increasing indices paired with finite nonzero values.

    A copy duplicates both lists in O(1+nnz) space and time. A move
    takes O(1). Read-only views borrow until replacement, move or drop.
    """

    var _size: Int
    var _indices: List[Int]
    var _values: List[Float64]

    def __init__(out self, size: Int) raises MatrixError:
        """Make a zero vector of any nonnegative size in O(1) space and time."""
        if size < 0:
            raise MatrixError.invalid_shape()
        self._size = size
        self._indices = List[Int]()
        self._values = List[Float64]()

    def __init__(
        out self, size: Int, entries: ImmSpan[SparseVectorEntry, _]
    ) raises MatrixError:
        """Copy m in-range finite pairs into a vector of nonnegative size.

        Sum each run exactly and round once, rejecting overflow. Empty
        input gives all zeros. O(1+m) work and O(1) scratch for ordered
        inputs, O(1+m log(m+1)) work and O(m) scratch otherwise.
        """
        self = Self(size)
        var ordered = True
        var unique = True
        var previous = -1
        for item in entries:
            if item.index < 0 or item.index >= size:
                raise MatrixError.index_out_of_bounds()
            if not isfinite(item.value):
                raise MatrixError.nonfinite_input()
            ordered &= item.index >= previous
            unique &= item.index != previous and item.value != 0
            previous = item.index
        if ordered:
            if unique:
                self._indices.reserve(len(entries))
                self._values.reserve(len(entries))
                for item in entries:
                    self._indices.append(item.index)
                    self._values.append(item.value)
            else:
                self._assemble(entries)
        else:
            var data = List[SparseVectorEntry](capacity=len(entries))
            for item in entries:
                data.append(item)
            sort[stable=True](data, lambda a, b: a.index < b.index)
            self._assemble(data)

    def _assemble(
        mut self, entries: ImmSpan[SparseVectorEntry, _]
    ) raises MatrixError:
        var start = 0
        while start < len(entries):
            var index = entries[start].index
            var stop = start + 1
            while stop < len(entries) and entries[stop].index == index:
                stop += 1
            var value = _sum_entries(entries[start:stop], lambda e: e.value)
            if not isfinite(value):
                raise MatrixError.arithmetic_failure()
            if value != 0:
                self._indices.append(index)
                self._values.append(value)
            start = stop

    def __len__(self) -> Int:
        """Return the logical size, including implicit zeros, in O(1)."""
        return self._size

    def nnz(self) -> Int:
        """Return the number of stored nonzeros in O(1)."""
        return len(self._values)

    def indices(self) -> ImmSpan[Int, origin_of(self._indices[0])]:
        """Borrow all stored indices in ascending order in O(1)."""
        return self._indices[:]

    def values(self) -> ImmSpan[Float64, origin_of(self._values[0])]:
        """Borrow all nonzero weights in index order in O(1)."""
        return self._values[:]

    def __getitem__(self, index: Int) raises MatrixError -> Float64:
        """Return the weight or +0 in O(log(2+nnz)) time and O(1) space.

        Reject indices outside [0, len(self)), including all on an empty vector.
        """
        if index < 0 or index >= self._size:
            raise MatrixError.index_out_of_bounds()
        var k = lower_bound(self.indices(), index)
        if k < self.nnz() and self._indices[k] == index:
            return self._values[k]
        return 0

    def scaled_add(
        self, other: Self, alpha: Float64 = 1, beta: Float64 = 1
    ) raises MatrixError -> Self:
        """Return alpha*self + beta*other, rounded once at each index.

        Require equal sizes and finite scales, even for empty vectors.
        Aliasing is valid. Omit zeros and reject overflow or more than
        Int.max//16 result pairs. O(1+p+q) total work for the two active
        support lengths, O(1+result nnz) storage including list growth.
        """
        if self._size != other._size:
            raise MatrixError.incompatible_shapes()
        if not isfinite(alpha) or not isfinite(beta):
            raise MatrixError.nonfinite_input()
        var result = Self(self._size)
        _merge_supports[True](
            result._indices,
            result._values,
            self.indices(),
            self.values(),
            other.indices(),
            other.values(),
            alpha,
            beta,
        )
        return result^

    def dot[
        width: Int = 1, *, exact: Bool = True
    ](self, other: Self) raises MatrixError -> Float64:
        """Multiply common entries of equal-length vectors in index order.

        Round once by default, or after each product and addition with
        exact=False. Reject nonfinite rounded results. Empty intersections
        return +0. O(1+nnz(self)+nnz(other)) worst-case work and O(1)
        space for width 1, 2, 4 or 8. Neither vector changes.
        """
        comptime assert width in (1, 2, 4, 8), "invalid sparse dot width"
        if self._size != other._size:
            raise MatrixError.incompatible_shapes()
        if not self.nnz() or not other.nnz():
            return 0
        comptime if exact:
            var state = _ExactDot(_Bins(fill=0))
            return self._intersect[width](other, state)
        else:
            var state = _OrderedDot(0)
            return self._intersect[width](other, state)

    def _intersect[
        width: Int
    ](
        self, other: Self, mut state: Some[_DotReduction]
    ) raises MatrixError -> Float64:
        var p = 0
        var q = 0
        while p < self.nnz() and q < other.nnz():
            var left = self._indices[p]
            var right = other._indices[q]
            if left < right:
                p += 1
            elif right < left:
                q += 1
            else:
                comptime if width > 1:
                    if self.nnz() - p >= width and other.nnz() - q >= width:
                        # SAFETY: both supports contain a full block. Each
                        # weight array has the length of its index array.
                        var a = self._indices.unsafe_ptr().unsafe_load[
                            width=width
                        ](p)
                        var b = other._indices.unsafe_ptr().unsafe_load[
                            width=width
                        ](q)
                        if a.eq(b).reduce_and():
                            state.add[width](
                                self._values.unsafe_ptr().unsafe_load[
                                    width=width
                                ](p),
                                other._values.unsafe_ptr().unsafe_load[
                                    width=width
                                ](q),
                            )
                            p += width
                            q += width
                            continue
                state.add[1](self._values[p], other._values[q])
                p += 1
                q += 1
        var result = state.finish()
        if not isfinite(result):
            raise MatrixError.arithmetic_failure()
        return result

    def outer(
        self, other: Self, *, max_bytes: Int = Int.max
    ) raises MatrixError -> CSRMatrix:
        """Return self times the transpose of other as owned compressed rows.

        Before allocating, bound the offset payload and all p*q possible
        pairs by max_bytes, for support sizes p and q. Reject overflow and
        omit rounded zeros. Empty supports still need len(self)+1 offsets.
        O(1+len(self)+p*q) time and reserved space, O(1) extra scratch.
        """
        comptime offset_size = size_of[Int]()
        comptime pair_size = offset_size + size_of[Float64]()
        if max_bytes < 0 or self._size >= max_bytes // offset_size:
            raise MatrixError.storage_bounds()
        var available = max_bytes - (self._size + 1) * offset_size
        if self.nnz() and other.nnz() > available // pair_size // self.nnz():
            raise MatrixError.storage_bounds()
        var result = CSRMatrix(self._size, other._size)
        var count = self.nnz() * other.nnz()
        if not count:
            return result^
        result._columns.reserve(count)
        result._values.reserve(count)
        for p in range(self.nnz()):
            var start = result.nnz()
            for q in range(other.nnz()):
                _emit(
                    result,
                    other._indices[q],
                    self._values[p] * other._values[q],
                )
            result._offsets[self._indices[p] + 1] = result.nnz() - start
        for i in range(self._size):
            result._offsets[i + 1] += result._offsets[i]
        return result^
