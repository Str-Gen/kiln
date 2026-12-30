"""Checked borrowed matrices. See docs/dense-matrix.md."""

from std.bit import count_trailing_zeros
from std.math import gcd, isfinite
from std.collections import Array, ImmSpan, MutSpan


union MatrixError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid matrix inputs or numerical failures. Pivots are zero based."""

    case invalid_shape()
    case storage_bounds()
    case overlapping_elements()
    case index_out_of_bounds()
    case incompatible_shapes()
    case nonfinite_input()
    case arithmetic_failure()
    case singular_pivot(Int)
    case unstable_pivot(Int)
    case invalid_tolerance()
    case asymmetric()
    case nonpositive_pivot(Int)


def _fits(count: Int, step: Int, before: Int, after: Int) -> Bool:
    # Each allowance is nonnegative. Avoid abs(Int.min) and avoid
    # multiplying until both endpoint offsets are known to fit.
    if count <= 1:
        return True
    if step < 0:
        return step >= -(before // (count - 1))
    return step <= after // (count - 1)


def _shared_cell(n: Int, m: Int, r: Int, c: Int) -> Bool:
    # The smallest nonzero collision has row and column separations
    # |c|/gcd and |r|/gcd. Only strides active in the view matter.
    if (n > 1 and r == 0) or (m > 1 and c == 0):
        return True
    if n == 1 or m == 1:
        return False
    var u = abs(r)
    var v = abs(c)
    if u > v * (m - 1) or v > u * (n - 1):
        return False
    # Enter the pinned binary GCD with the first operand odd after
    # its common power of two is removed.
    if count_trailing_zeros(u) > count_trailing_zeros(v):
        u, v = v, u
    var divisor = gcd(u, v)
    return abs(c) // divisor < n and abs(r) // divisor < m


def _slice_axis(
    start: Int, count: Int, step: Int, length: Int
) raises MatrixError:
    if start < 0 or start > length:
        raise MatrixError.index_out_of_bounds()
    if count == 0:
        return
    if start == length or not _fits(count, step, start, length - 1 - start):
        raise MatrixError.index_out_of_bounds()
    if count > 1 and step == 0:
        raise MatrixError.overlapping_elements()


struct MatrixView[mut: Bool, //, T: AnyType, origin: Origin[mut=mut]](
    ImplicitlyCopyable
):
    """Borrow distinct cells in a Span with signed row and column strides.

    A copy, transpose or slice aliases the same backing elements and
    preserves the span's mutability and lifetime. Keep storage alive and
    stable. Do not resize it while borrowed. Separate views may overlap.
    Writes through mutable references are visible in every alias.
    Descriptors need O(1) space and copy no elements.
    """

    var _data: Span[Self.T, Self.origin]
    var _rows: Int
    var _cols: Int
    var _offset: Int
    var _r: Int
    var _c: Int

    def __init__(
        out self,
        data: Span[Self.T, Self.origin],
        rows: Int,
        cols: Int,
        *,
        offset: Int = 0,
        row_stride: Optional[Int] = None,
        col_stride: Int = 1,
    ) raises MatrixError:
        """Map (i,j) to offset+i*row_stride+j*col_stride, in elements.

        Row stride defaults to cols. Reject negative sizes, out-of-span
        cells and internal aliases. Empty views accept 0<=offset<=len(data).
        Normalize unused strides to zero. No reads or writes. O(1) with
        fixed-width Int, at most O(log(len(data)+2)) word operations.
        """
        if rows < 0 or cols < 0:
            raise MatrixError.invalid_shape()
        if offset < 0 or offset > len(data):
            raise MatrixError.storage_bounds()
        var r = row_stride.or_else(cols) if rows > 1 and cols > 0 else 0
        var c = col_stride if cols > 1 and rows > 0 else 0
        if rows and cols:
            var after = len(data) - offset
            if after == 0 or not _fits(rows, r, offset, after - 1):
                raise MatrixError.storage_bounds()
            var extent = (rows - 1) * r
            if not _fits(
                cols, c, offset + min(0, extent), after - 1 - max(0, extent)
            ):
                raise MatrixError.storage_bounds()
            if _shared_cell(rows, cols, r, c):
                raise MatrixError.overlapping_elements()
        self._data = data
        self._rows = rows
        self._cols = cols
        self._offset = offset
        self._r = r
        self._c = c

    def rows(self) -> Int __accesses(none Self.origin):
        """Return the logical row count in O(1), including for empty views."""
        return self._rows

    def cols(self) -> Int __accesses(none Self.origin):
        """Return the logical column count in O(1), even for zero rows."""
        return self._cols

    def row_stride(self) -> Int __accesses(none Self.origin):
        """Return the signed row step in elements, zero when unused. O(1)."""
        return self._r

    def col_stride(self) -> Int __accesses(none Self.origin):
        """Return the signed column step, zero when unused. O(1)."""
        return self._c

    def _index(self, i: Int, j: Int) -> Int __accesses(none Self.origin):
        return self._offset + i * self._r + j * self._c

    def __getitem__(
        self, row: Int, col: Int
    ) raises MatrixError -> ref[Self.origin] Self.T __accesses(
        none Self.origin
    ):
        """Borrow one cell in O(1), writable for mutable spans.

        Require 0<=row<rows and 0<=col<cols. Empty views reject all
        indices. A returned reference borrows the backing storage.
        """
        if row < 0 or row >= self._rows or col < 0 or col >= self._cols:
            raise MatrixError.index_out_of_bounds()
        return self._data[self._index(row, col)]

    def transpose(self) -> Self __accesses(none Self.origin):
        """Return an O(1) alias with axes exchanged, including empty axes."""
        var view = self
        view._rows = self._cols
        view._cols = self._rows
        view._r = self._c
        view._c = self._r
        return view

    def slice(
        self,
        row: Int,
        col: Int,
        rows: Int,
        cols: Int,
        *,
        row_step: Int = 1,
        col_step: Int = 1,
    ) raises MatrixError -> Self __accesses(none Self.origin):
        """Return a checked O(1) alias starting at (row,col).

        Use nonnegative counts and signed steps in logical indices.
        Each nonempty axis must stay inside its parent without repeats.
        An empty axis allows a start through its one-past-end position.
        Do not read, write or copy cells, including on failure.
        """
        if rows < 0 or cols < 0:
            raise MatrixError.invalid_shape()
        _slice_axis(row, rows, row_step, self._rows)
        _slice_axis(col, cols, col_step, self._cols)
        var view = self
        if rows and cols:
            view._offset = self._index(row, col)
        view._rows = rows
        view._cols = cols
        # The difference of two valid physical indices is representable.
        # Avoid even forming that difference for an unused axis.
        view._r = self._r * row_step if rows > 1 and cols > 0 else 0
        view._c = self._c * col_step if cols > 1 and rows > 0 else 0
        return view


def _storage_size(rows: Int, cols: Int) raises MatrixError -> Int:
    if rows and cols > Int.max // 8 // rows:
        raise MatrixError.invalid_shape()
    return rows * cols


def _check_finite(
    a: MatrixView[Float64, _]
) raises MatrixError __accesses(imm a.origin):
    if not a.cols():
        return
    for i in range(a.rows()):
        for j in range(a.cols()):
            if not isfinite(a._data[a._index(i, j)]):
                raise MatrixError.nonfinite_input()


def _product_size(
    a: MatrixView[Float64, _], b: MatrixView[Float64, _]
) raises MatrixError -> Int __accesses(imm a.origin, imm b.origin):
    if a.cols() != b.rows():
        raise MatrixError.incompatible_shapes()
    var size = _storage_size(a.rows(), b.cols())
    if size:
        _check_finite(a)
        _check_finite(b)
    return size


def _check_result(data: ImmSpan[Float64, _]) raises MatrixError:
    for value in data:
        if not isfinite(value):
            raise MatrixError.arithmetic_failure()


def matmul_scalar(
    a: MatrixView[Float64, _], b: MatrixView[Float64, _]
) raises MatrixError -> List[Float64] __accesses(imm a.origin, imm b.origin):
    """Multiply m by k and k by n views, returning an owned row-major list.

    Validate inner sizes and output byte count first. Empty output skips
    all element checks. Require finite inputs otherwise. Reduce each dot
    product in increasing index order with Float64 fused multiply-add
    from +0, including zero for k=0. Reject nonfinite results. The views
    may alias and remain untouched on every path. Worst-case O(1+mn(k+1))
    time, mn output elements and constant scratch.
    """
    var size = _product_size(a, b)
    var result = List[Float64](capacity=size)
    if not size:
        return result^
    for i in range(a.rows()):
        for j in range(b.cols()):
            var total = Float64(0)
            for p in range(a.cols()):
                total = a._data[a._index(i, p)].fma(
                    b._data[b._index(p, j)], total
                )
            result.append(total)
    _check_result(result)
    return result^


comptime _TILE = 32


@always_inline
def _micro[
    height: Int, vectors: Int, width: Int
](
    a: MatrixView[Float64, _],
    block: ImmSpan[Float64, _],
    base: Int,
    pitch: Int,
    dst: MutSpan[Float64, _],
    n: Int,
    i: Int,
    j: Int,
    k: Int,
    kc: Int,
) __accesses(imm a.origin):
    # SAFETY: the caller keeps the whole microtile inside this panel
    # and the fresh output, with live initialized rows and no alias
    # between source and destination. Use scalar alignment throughout.
    comptime V = SIMD[.float64, width]
    var acc = Array[V, height * vectors](fill=V(0))
    var source = block.unsafe_ptr()
    var target = dst.unsafe_ptr()
    comptime for r in range(height):
        comptime for v in range(vectors):
            acc[r * vectors + v] = target.unsafe_load[width=width](
                (i + r) * n + j + v * width
            )
    for p in range(kc):
        var y = Array[V, vectors](fill=V(0))
        comptime for v in range(vectors):
            y[v] = source.unsafe_load[width=width](base + p * pitch + v * width)
        comptime for r in range(height):
            var x = V(a._data[a._index(i + r, k + p)])
            comptime for v in range(vectors):
                acc[r * vectors + v] = x.fma(y[v], acc[r * vectors + v])
    comptime for r in range(height):
        comptime for v in range(vectors):
            target.unsafe_store[width=width](
                (i + r) * n + j + v * width, acc[r * vectors + v]
            )


def _row_group[
    height: Int, width: Int
](
    a: MatrixView[Float64, _],
    block: ImmSpan[Float64, _],
    base: Int,
    pitch: Int,
    dst: MutSpan[Float64, _],
    n: Int,
    i: Int,
    j: Int,
    k: Int,
    nc: Int,
    kc: Int,
) __accesses(imm a.origin):
    var col = 0
    while nc - col >= 2 * width:
        _micro[height, 2, width](
            a, block, base + col, pitch, dst, n, i, j + col, k, kc
        )
        col += 2 * width
    if nc - col >= width:
        _micro[height, 1, width](
            a, block, base + col, pitch, dst, n, i, j + col, k, kc
        )
        col += width
    # Reuse narrower microtiles for the remaining complete groups.
    # Their k order and row bounds are the same as the full-width path.
    comptime for tail in [4, 2]:
        comptime if width > tail:
            if nc - col >= tail:
                _micro[height, 1, tail](
                    a, block, base + col, pitch, dst, n, i, j + col, k, kc
                )
                col += tail
    for q in range(col, nc):
        for r in range(height):
            var index = (i + r) * n + j + q
            var value = dst[index]
            for p in range(kc):
                value = a._data[a._index(i + r, k + p)].fma(
                    block[base + p * pitch + q], value
                )
            dst[index] = value


def _panel[
    width: Int
](
    a: MatrixView[Float64, _],
    block: ImmSpan[Float64, _],
    base: Int,
    pitch: Int,
    dst: MutSpan[Float64, _],
    n: Int,
    j: Int,
    k: Int,
    nc: Int,
    kc: Int,
) __accesses(imm a.origin):
    comptime if width == 1:
        for i in range(a.rows()):
            var out_start = i * n + j
            for p in range(kc):
                var x = a._data[a._index(i, k + p)]
                var offset = base + p * pitch
                for q in range(nc):
                    dst[out_start + q] = x.fma(
                        block[offset + q], dst[out_start + q]
                    )
    else:
        var i = 0
        while a.rows() - i >= 4:
            _row_group[4, width](a, block, base, pitch, dst, n, i, j, k, nc, kc)
            i += 4
        while i < a.rows():
            _row_group[1, width](a, block, base, pitch, dst, n, i, j, k, nc, kc)
            i += 1


def _packed_panel[
    width: Int
](
    a: MatrixView[Float64, _],
    b: MatrixView[Float64, _],
    dst: MutSpan[Float64, _],
    j: Int,
    k: Int,
    nc: Int,
    kc: Int,
) __accesses(imm a.origin, imm b.origin):
    var buffer = Array[Float64, _TILE * _TILE](fill=0)
    for p in range(kc):
        for q in range(nc):
            buffer[p * _TILE + q] = b._data[b._index(k + p, j + q)]
    _panel[width](a, Span(buffer), 0, _TILE, dst, b.cols(), j, k, nc, kc)


def matmul[
    width: Int = 1
](
    a: MatrixView[Float64, _], b: MatrixView[Float64, _]
) raises MatrixError -> List[Float64] __accesses(imm a.origin, imm b.origin):
    """Blocked multiplication with the same contract as matmul_scalar.

    Use width 1 for the scalar kernel or 2, 4 or 8 lanes across
    independent columns. Finish with narrower vectors and at most one
    scalar column. Traverse 32 by 32 panels of the right input. Borrow
    contiguous rows directly. Pack one panel for general strides.
    Same ordered fused reduction, validation and ownership. O(1+mn(k+1))
    worst-case work, mn output elements plus at most 1024 scratch values,
    a fixed number of SIMD vectors and O(1) indices.
    """
    comptime assert (
        width == 1 or width == 2 or width == 4 or width == 8
    ), "matmul width must be 1, 2, 4 or 8"
    var size = _product_size(a, b)
    var result = List[Float64](length=size, fill=0)
    if size and a.cols():
        for j in range(0, b.cols(), _TILE):
            var nc = min(_TILE, b.cols() - j)
            for k in range(0, a.cols(), _TILE):
                var kc = min(_TILE, a.cols() - k)
                if b.col_stride() == 1:
                    _panel[width](
                        a,
                        b._data.as_imm(),
                        b._index(k, j),
                        b.row_stride(),
                        Span(result),
                        b.cols(),
                        j,
                        k,
                        nc,
                        kc,
                    )
                else:
                    _packed_panel[width](a, b, Span(result), j, k, nc, kc)
        _check_result(result)
    return result^


def _validate_triangle(
    a: MatrixView[Float64, _], rhs: ImmSpan[Float64, _], upper: Bool, unit: Bool
) raises MatrixError __accesses(imm a.origin):
    var n = a.rows()
    if n != a.cols():
        raise MatrixError.invalid_shape()
    if n != len(rhs):
        raise MatrixError.incompatible_shapes()
    for x in rhs:
        if not isfinite(x):
            raise MatrixError.nonfinite_input()
    for i in range(n):
        var first = i + Int(unit) if upper else 0
        var end = n if upper else i + Int(not unit)
        for j in range(first, end):
            var c = a._data[a._index(i, j)]
            if not isfinite(c):
                raise MatrixError.nonfinite_input()
            if i == j and c == 0:
                raise MatrixError.singular_pivot(i)


def _substitute(
    a: MatrixView[Float64, _],
    solution: MutSpan[Float64, _],
    upper: Bool,
    unit: Bool,
    band: Int = Int.max,
) raises MatrixError __accesses(imm a.origin):
    # The first t entries in solve order contain the final solution.
    # This internal routine assumes validated coefficients and pivots.
    var n = a.rows()
    for t in range(n):
        var i = n - 1 - t if upper else t
        var value = solution[i]
        # Only skip leading products known to be zero. Replay even
        # those when the starting accumulator might be negative zero.
        var start = max(0, t - band) if value != 0 else 0
        for p in range(start, t):
            var j = n - 1 - p if upper else p
            value = (-a._data[a._index(i, j)]).fma(solution[j], value)
        if not unit:
            value /= a._data[a._index(i, i)]
        if not isfinite(value):
            raise MatrixError.arithmetic_failure()
        solution[i] = value


def triangular_solve(
    a: MatrixView[Float64, _],
    rhs: ImmSpan[Float64, _],
    *,
    upper: Bool = False,
    unit_diagonal: Bool = False,
) raises MatrixError -> List[Float64] __accesses(imm a.origin):
    """Solve a square lower or upper system into an independent vector.

    Check shape, then length and finite RHS, then active cells in row
    order. Require finite coefficients and report either signed zero on
    a stored diagonal as singular_pivot(i), zero based. Never read the
    opposite triangle or an implicit unit diagonal. Use fused updates
    in substitution order. Reject nonfinite solutions. This tests exact
    zero and does not estimate conditioning. Empty systems give [].
    Read-only inputs may alias and remain unchanged on failure.
    O(n*n+1) worst-case work, n output values and O(1) scratch.
    """
    _validate_triangle(a, rhs, upper, unit_diagonal)
    var result = List[Float64](capacity=len(rhs))
    for value in rhs:
        result.append(value)
    _substitute(a, Span(result), upper, unit_diagonal)
    return result^


def _factor_lu(
    mut data: List[Float64],
    mut permutation: List[Int],
    peaks: List[Float64],
    tolerance: Float64,
) raises MatrixError:
    var n = len(permutation)
    for k in range(n):
        var pivot = k
        var peak = abs(data[k * n + k])
        for i in range(k + 1, n):
            var candidate = abs(data[i * n + k])
            if candidate > peak:
                peak = candidate
                pivot = i
        if peak == 0:
            raise MatrixError.singular_pivot(k)
        if tolerance > 0 and peak < peaks[k] and peak / peaks[k] <= tolerance:
            raise MatrixError.unstable_pivot(k)
        if k != pivot:
            # Include columns before k. These are multipliers from earlier
            # eliminations and must follow their original equations.
            for j in range(n):
                var tmp = data[k * n + j]
                data[k * n + j] = data[pivot * n + j]
                data[pivot * n + j] = tmp
            var old = permutation[k]
            permutation[k] = permutation[pivot]
            permutation[pivot] = old
        var diagonal = data[k * n + k]
        for i in range(k + 1, n):
            var entry = data[i * n + k]
            # Divide directly. Even when the reciprocal of the pivot
            # overflows, the multiplier has magnitude at most one.
            var factor = entry / diagonal
            if factor == 0 and entry != 0:
                raise MatrixError.arithmetic_failure()
            data[i * n + k] = factor
            # A zero multiplier leaves the finite trailing row
            # unchanged. This is common for structured Jacobians.
            if factor == 0:
                continue
            for j in range(k + 1, n):
                var value = (-factor).fma(data[k * n + j], data[i * n + j])
                if not isfinite(value):
                    raise MatrixError.arithmetic_failure()
                data[i * n + j] = value


@inline(.always)
def _default_lu_tolerance(n: Int) -> Float64:
    return 1.7763568394002505e-15 * Float64(n)


def _solve_lu_into(
    factors: List[Float64],
    permutation: List[Int],
    rhs: ImmSpan[Float64, _],
    mut x: List[Float64],
    lower: Int = Int.max,
    upper: Int = Int.max,
) raises MatrixError:
    # Internally require valid packed factors, n inputs and an empty
    # output. Never expose a partial solution if either solve fails.
    var n = len(permutation)
    for index in permutation:
        var value = rhs[index]
        if not isfinite(value):
            raise MatrixError.nonfinite_input()
        x.append(value)
    var packed = MatrixView(Span(factors), n, n)
    _substitute(packed, Span(x), False, True, lower)
    _substitute(packed, Span(x), True, False, upper)


struct LUFactorization(Copyable, Movable, Sized):
    """Owned partial-pivot LU of a finite square Float64 matrix.

    For row permutation p, A[p[i],j]=(LU)[i,j] to rounding error.
    L is unit lower triangular and U is upper triangular. Store n*n
    values and n indices. Copies take O(n*n+1) time and space. No
    references escape. Every query is read-only and independently reusable.
    """

    var _lu: List[Float64]
    var _permutation: List[Int]

    def __init__(
        out self,
        a: MatrixView[Float64, _],
        *,
        pivot_tolerance: Optional[Float64] = None,
    ) raises MatrixError __accesses(imm a.origin):
        """Copy the matrix and factor with first-maximum pivot ties.

        Require a square input with representable storage. Accept size
        zero. Check a finite tolerance in [0,1), default 8*n*2**-52,
        then all entries. A computed zero pivot is singular_pivot(k).
        Report unstable_pivot(k) when a nonzero pivot is at most the
        tolerance times the original column peak. Zero tolerance disables
        this heuristic. Neither test certifies the exact rank.
        Reject nonfinite updates and nonzero multipliers lost to zero.
        No input mutation. O(n**3+1) time and O(n) temporary space.
        """
        var n = a.rows()
        if n != a.cols():
            raise MatrixError.invalid_shape()
        var size = _storage_size(n, n)
        var tolerance = pivot_tolerance.or_else(_default_lu_tolerance(n))
        if not isfinite(tolerance) or tolerance < 0 or tolerance >= 1:
            raise MatrixError.invalid_tolerance()
        var data = List[Float64](capacity=size)
        var permutation = List[Int](capacity=n)
        var peaks = List[Float64](length=n, fill=0)
        for i in range(n):
            permutation.append(i)
            for j in range(n):
                var value = a._data[a._index(i, j)]
                if not isfinite(value):
                    raise MatrixError.nonfinite_input()
                peaks[j] = max(peaks[j], abs(value))
                data.append(value)
        _factor_lu(data, permutation, peaks, tolerance)
        self._lu = data^
        self._permutation = permutation^

    def __len__(self) -> Int:
        """Return the system order n in O(1)."""
        return len(self._permutation)

    def permutation(self) -> List[Int]:
        """Copy the n original row indices in factor order. O(n+1)."""
        return self._permutation.copy()

    def _index(self, i: Int, j: Int) raises MatrixError -> Int:
        var n = len(self)
        if i < 0 or i >= n or j < 0 or j >= n:
            raise MatrixError.index_out_of_bounds()
        return i * n + j

    def lower(self, i: Int, j: Int) raises MatrixError -> Float64:
        """Read L[i,j], including ones on its diagonal. Require both indices
        in [0,n). Reject all indices for size zero. O(1) time and scratch.
        """
        var pos = self._index(i, j)
        if i <= j:
            return Float64(1 if i == j else 0)
        return self._lu[pos]

    def upper(self, i: Int, j: Int) raises MatrixError -> Float64:
        """Read U[i,j], zero below the diagonal. Require both indices
        in [0,n). Reject all indices for size zero. O(1) time and scratch.
        """
        var pos = self._index(i, j)
        return self._lu[pos] if i <= j else 0

    def solve(
        self, rhs: ImmSpan[Float64, _]
    ) raises MatrixError -> List[Float64]:
        """Return an owned solution to A*x=rhs for n finite entries.

        Apply the row permutation then both substitutions. Reject any
        nonfinite result without changing rhs or the factors. Empty
        systems give []. O(n*n+1) work, n outputs and O(1) scratch.
        """
        var n = len(self)
        if len(rhs) != n:
            raise MatrixError.incompatible_shapes()
        var x = List[Float64](capacity=n)
        _solve_lu_into(self._lu, self._permutation, rhs, x)
        return x^

    def solve_many[
        width: Int = 1
    ](self, rhs: MatrixView[Float64, _]) raises MatrixError -> List[
        Float64
    ] __accesses(imm rhs.origin):
        """Solve A X = rhs for k columns, returning an owned row-major n by k X.

        Require n rows and finite input. Either empty axis returns [].
        Apply the same permutation and fused order as solve. Reject any
        nonfinite result without exposing partial output. No change to
        factors or input and no escaping references. O(1+n*n*k) work,
        O(n*k) output and O(width) scratch for a fixed positive
        power-of-two width. Only full groups use vector arithmetic.
        """
        comptime assert width > 0 and (width & (width - 1)) == 0
        var n = len(self)
        if rhs.rows() != n:
            raise MatrixError.incompatible_shapes()
        var count = rhs.cols()
        if not n or not count:
            return List[Float64]()
        var x = List[Float64](capacity=_storage_size(n, count))
        for index in self._permutation:
            for c in range(count):
                var value = rhs._data[rhs._index(index, c)]
                if not isfinite(value):
                    raise MatrixError.nonfinite_input()
                x.append(value)
        var end = 0
        comptime if width > 1:
            end = count - count % width
        comptime for upper in [False, True]:
            for t in range(n):
                var i = n - 1 - t if upper else t
                comptime if width > 1:
                    var ptr = x.unsafe_ptr()
                    for c in range(0, end, width):
                        # SAFETY: Each row has count initialized cells,
                        # c+width <= count, and i,j are in [0,n). The
                        # dependency rows j are already complete and
                        # distinct from i. No extra alignment is needed.
                        var block = ptr.unsafe_load[width=width](i * count + c)
                        for p in range(t):
                            var j = n - 1 - p if upper else p
                            var coeff = SIMD[.float64, width](
                                -self._lu[i * n + j]
                            )
                            var solved = ptr.unsafe_load[width=width](
                                j * count + c
                            )
                            block = coeff.fma(solved, block)
                        comptime if upper:
                            block /= self._lu[i * n + i]
                        if not isfinite(block).reduce_and():
                            raise MatrixError.arithmetic_failure()
                        ptr.unsafe_store[width=width](i * count + c, block)
                if end < count:
                    for p in range(t):
                        var j = n - 1 - p if upper else p
                        var coeff = -self._lu[i * n + j]
                        for c in range(end, count):
                            x[i * count + c] = coeff.fma(
                                x[j * count + c], x[i * count + c]
                            )
                    for c in range(end, count):
                        comptime if upper:
                            x[i * count + c] /= self._lu[i * n + i]
                        if not isfinite(x[i * count + c]):
                            raise MatrixError.arithmetic_failure()
        return x^
