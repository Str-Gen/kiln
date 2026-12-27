"""Owned row-packed symmetric and Hermitian matrices."""

from std.collections import Array, ImmSpan
from std.complex import ComplexFloat64
from std.math import isfinite
from std.sys import size_of

from .dense_matrix import MatrixError, MatrixView, _check_result


def _count(n: Int, element_size: Int) raises MatrixError -> Int:
    if n < 0:
        raise MatrixError.invalid_shape()
    var size = Int128(n) * (Int128(n) + 1) // 2
    if size > Int128(Int.max // element_size):
        raise MatrixError.invalid_shape()
    return Int(size)


@inline(.always)
def _triangle[upper: Bool](n: Int, i: Int, j: Int) raises MatrixError -> Int:
    if i < 0 or j < 0 or i >= n or j >= n:
        raise MatrixError.index_out_of_bounds()
    var lo = min(i, j)
    var hi = max(i, j)
    # Twice the packed length fits because each cell takes at least
    # eight bytes. Mirror to the selected triangle before indexing.
    comptime if upper:
        return lo * (2 * n - lo + 1) // 2 + (hi - lo)
    else:
        return hi * (hi + 1) // 2 + lo


def _dense_count(n: Int, element_size: Int) raises MatrixError -> Int:
    if n and n > Int.max // element_size // n:
        raise MatrixError.invalid_shape()
    return n * n


def _validate(x: ImmSpan[Float64, _], n: Int) raises MatrixError:
    if len(x) != n:
        raise MatrixError.incompatible_shapes()
    for v in x:
        if not isfinite(v):
            raise MatrixError.nonfinite_input()


def _width[w: Int]():
    comptime assert (
        w == 1 or w == 2 or w == 4 or w == 8
    ), "packed width must be 1, 2, 4 or 8"


struct SymmetricMatrix[upper: Bool = False](Copyable, Movable):
    """Own finite Float64 values from one triangle, packed by rows.

    Select upper=True to store columns i through n-1 of each row i.
    Otherwise store columns 0 through i. Mutating either half affects
    the reflected coordinate. Copies own independent storage.
    """

    var _n: Int
    var _values: List[Float64]

    def __init__(out self, n: Int) raises MatrixError:
        """Create an all-zero square in O(n²+1) time and storage."""
        self._n = n
        self._values = List[Float64](length=_count(n, 8), fill=0)

    def __init__(
        out self, n: Int, packed: ImmSpan[Float64, _]
    ) raises MatrixError:
        """Copy exactly n(n+1)/2 finite cells in O(n²+1) time and space."""
        var size = _count(n, 8)
        if len(packed) != size:
            raise MatrixError.storage_bounds()
        _validate(packed, size)
        self._n = n
        self._values = List[Float64](capacity=size)
        self._values.extend(packed)

    @staticmethod
    def from_dense(
        a: MatrixView[Float64, _]
    ) raises MatrixError -> Self __accesses(imm a.origin):
        """Check exact symmetry and copy a finite square. O(n²+1)."""
        if a.rows() != a.cols():
            raise MatrixError.incompatible_shapes()
        var n = a.rows()
        var result = Self(n)
        var k = 0
        for i in range(n):
            var first = i if Self.upper else 0
            var stop = n if Self.upper else i + 1
            for j in range(first, stop):
                var v = a[i, j]
                var mirror = a[j, i]
                if not isfinite(v) or not isfinite(mirror):
                    raise MatrixError.nonfinite_input()
                if v != mirror:
                    raise MatrixError.asymmetric()
                result._values[k] = v
                k += 1
        return result^

    def rows(self) -> Int:
        """Order of the square in O(1)."""
        return self._n

    def cols(self) -> Int:
        """Order of the square in O(1)."""
        return self._n

    def stored_count(self) -> Int:
        """Return the number of packed cells including zeros in O(1)."""
        return len(self._values)

    def values(self) -> ImmSpan[Float64, origin_of(self._values[0])]:
        """Borrow packed values until the next mutation or move. O(1)."""
        return Span(self._values)

    def __getitem__(self, i: Int, j: Int) raises MatrixError -> Float64:
        """Read a cell through either triangle in O(1)."""
        return self._values[_triangle[Self.upper](self._n, i, j)]

    def set(mut self, i: Int, j: Int, value: Float64) raises MatrixError:
        """Assign a finite value to a symmetric pair in O(1)."""
        var k = _triangle[Self.upper](self._n, i, j)
        if not isfinite(value):
            raise MatrixError.nonfinite_input()
        self._values[k] = value

    def to_dense(self) raises MatrixError -> List[Float64]:
        """Return an independent row-major list in O(n²+1) time and space."""
        var n = self._n
        var result = List[Float64](length=_dense_count(n, 8), fill=0)
        var k = 0
        for i in range(n):
            var first = i if Self.upper else 0
            var stop = n if Self.upper else i + 1
            for j in range(first, stop):
                result[i * n + j] = self._values[k]
                result[j * n + i] = self._values[k]
                k += 1
        return result^

    @inline(.always)
    def _diagonal[
        rows: Int
    ](
        self,
        first: Int,
        x: ImmSpan[Float64, _],
        mut totals: Array[Float64, rows],
    ) raises MatrixError:
        # Accumulate all contributions internal to this square, in order.
        comptime for r in range(rows):
            comptime for c in range(rows):
                var v = self[first + r, first + c]
                totals[r] = v.fma(x[first + c], totals[r])

    def _block[
        rows: Int, width: Int
    ](
        self, first: Int, x: ImmSpan[Float64, _], mut y: List[Float64]
    ) raises MatrixError:
        # The rows share either the prefix below or the suffix above
        # their diagonal square. Update the reflected segment in place.
        comptime V = SIMD[DType.float64, width]
        var total = Array[Float64, rows](fill=0)
        var base = Array[Int, rows](fill=0)
        var n = self._n
        var j = first + rows if Self.upper else 0
        var stop = n if Self.upper else first
        comptime for r in range(rows):
            var i = first + r
            total[r] = y[i]
            comptime if Self.upper:
                base[r] = i * (2 * n - i + 1) // 2 - i
            else:
                base[r] = i * (i + 1) // 2
        comptime if Self.upper:
            self._diagonal[rows](first, x, total)
        comptime if width > 1:
            while j <= stop - width:
                # SAFETY: [j,j+width) fits in all rows and both vectors.
                # It does not intersect the current diagonal block.
                var mirror = y.unsafe_ptr().unsafe_load[width=width](j)
                var part = x.unsafe_ptr().unsafe_load[width=width](j)
                comptime for r in range(rows):
                    var v = self._values.unsafe_ptr().unsafe_load[width=width](
                        base[r] + j
                    )
                    mirror = v.fma(V(x[first + r]), mirror)
                    comptime for lane in range(width):
                        total[r] = v[lane].fma(part[lane], total[r])
                y.unsafe_ptr().unsafe_store[width=width](j, mirror)
                j += width
        while j < stop:
            var other = y[j]
            comptime for r in range(rows):
                var v = self._values[base[r] + j]
                total[r] = v.fma(x[j], total[r])
                other = v.fma(x[first + r], other)
            y[j] = other
            j += 1
        comptime if not Self.upper:
            self._diagonal[rows](first, x, total)
        comptime for r in range(rows):
            y[first + r] = total[r]

    def matvec[
        width: Int = 1
    ](self, x: ImmSpan[Float64, _]) raises MatrixError -> List[Float64]:
        """Multiply by a finite n-vector in increasing column order.

        Use fused multiply-add. Reject a nonfinite sum. O(n²+1) time,
        n returned cells and constant scratch for a fixed lane count.
        """
        _width[width]()
        var n = self._n
        _validate(x, n)
        var result = List[Float64](length=n, fill=0)
        var i = 0
        comptime if width > 1:
            while i <= n - 4:
                self._block[4, width](i, x, result)
                i += 4
        while i < n:
            self._block[1, width](i, x, result)
            i += 1
        _check_result(result)
        return result^

    def rank_one_update[
        width: Int = 1
    ](mut self, alpha: Float64, x: ImmSpan[Float64, _]) raises MatrixError:
        """Add alpha*x*xᵀ atomically. Require all inputs and results finite.

        Scale the smaller index first, then use a fused multiply-add.
        O(n²+1) time and temporary storage. A zero scale only validates.
        """
        _width[width]()
        var n = self._n
        _validate(x, n)
        if not isfinite(alpha):
            raise MatrixError.nonfinite_input()
        if alpha == 0:
            return
        # SAFETY: the loops cover every slot exactly once without
        # reading next or raising before all writes are complete.
        var next = List[Float64](unsafe_uninit_length=len(self._values))
        var finite = True
        var k = 0
        for i in range(n):
            var j = i if Self.upper else 0
            var stop = n if Self.upper else i + 1
            comptime if width > 1:
                comptime V = SIMD[DType.float64, width]
                var xi = V(x[i])
                while j <= stop - width:
                    # SAFETY: the lanes all belong to this packed row.
                    # next has separate storage, so x cannot alias it.
                    var old = self._values.unsafe_ptr().unsafe_load[
                        width=width
                    ](k)
                    var part = x.unsafe_ptr().unsafe_load[width=width](j)
                    comptime if Self.upper:
                        old = (xi * alpha).fma(part, old)
                    else:
                        old = (part * alpha).fma(xi, old)
                    finite &= isfinite(old).reduce_and()
                    next.unsafe_ptr().unsafe_store[width=width](k, old)
                    j += width
                    k += width
            while j < stop:
                var scaled = alpha * x[min(i, j)]
                var updated = scaled.fma(x[max(i, j)], self._values[k])
                finite &= isfinite(updated)
                next.unsafe_ptr().unsafe_offset(k).unsafe_write(updated)
                j += 1
                k += 1
        if not finite:
            raise MatrixError.arithmetic_failure()
        self._values = next^


def _complex_value(z: ComplexFloat64, diagonal: Bool) raises MatrixError:
    if not isfinite(z.re) or not isfinite(z.im):
        raise MatrixError.nonfinite_input()
    if diagonal and z.im != 0:
        raise MatrixError.asymmetric()


struct HermitianMatrix[upper: Bool = False](Copyable, Movable):
    """Own a row-packed complex square with conjugate symmetry.

    Store a real diagonal and one triangle in the same order as
    SymmetricMatrix. Copies are independent.
    """

    var _n: Int
    var _values: List[ComplexFloat64]

    def __init__(out self, n: Int) raises MatrixError:
        """Build a zero matrix in O(n²+1) time and space."""
        self._n = n
        self._values = List[ComplexFloat64](
            length=_count(n, size_of[ComplexFloat64]()), fill=ComplexFloat64(0)
        )

    def __init__(
        out self, n: Int, packed: ImmSpan[ComplexFloat64, _]
    ) raises MatrixError:
        """Copy exactly n(n+1)/2 finite cells with a real diagonal. O(n²+1)."""
        var size = _count(n, size_of[ComplexFloat64]())
        if len(packed) != size:
            raise MatrixError.storage_bounds()
        var values = List[ComplexFloat64](capacity=size)
        var k = 0
        for i in range(n):
            var first = i if Self.upper else 0
            var stop = n if Self.upper else i + 1
            for j in range(first, stop):
                _complex_value(packed[k], i == j)
                values.append(packed[k])
                k += 1
        self._n = n
        self._values = values^

    def rows(self) -> Int:
        """Order of the square in O(1)."""
        return self._n

    def cols(self) -> Int:
        """Order of the square in O(1)."""
        return self._n

    def stored_count(self) -> Int:
        """Return the number of packed cells in O(1)."""
        return len(self._values)

    def values(self) -> ImmSpan[ComplexFloat64, origin_of(self._values[0])]:
        """Borrow packed values until mutation or movement. O(1)."""
        return Span(self._values)

    def __getitem__(self, i: Int, j: Int) raises MatrixError -> ComplexFloat64:
        """Read a cell, conjugating a reflected value in O(1)."""
        var v = self._values[_triangle[Self.upper](self._n, i, j)]
        if i > j if Self.upper else i < j:
            return v.conj()
        return v

    def set(mut self, i: Int, j: Int, value: ComplexFloat64) raises MatrixError:
        """Write one finite cell in O(1). Require a real diagonal."""
        var k = _triangle[Self.upper](self._n, i, j)
        _complex_value(value, i == j)
        if i > j if Self.upper else i < j:
            self._values[k] = value.conj()
        else:
            self._values[k] = value

    def to_dense(self) raises MatrixError -> List[ComplexFloat64]:
        """Return an independent row-major list in O(n²+1) time and space."""
        var n = self._n
        var result = List[ComplexFloat64](
            length=_dense_count(n, size_of[ComplexFloat64]()),
            fill=ComplexFloat64(0),
        )
        var k = 0
        for i in range(n):
            var first = i if Self.upper else 0
            var stop = n if Self.upper else i + 1
            for j in range(first, stop):
                var v = self._values[k]
                result[i * n + j] = v
                if i != j:
                    result[j * n + i] = v.conj()
                k += 1
        return result^
