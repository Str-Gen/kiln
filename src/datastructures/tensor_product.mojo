"""Ordered tensor products and contractions over borrowed views."""
from std.collections import Array, ImmSpan
from std.math import isfinite
from .dense_matrix import MatrixView
from .multi_array import MultiArray
from .tensor_view import TensorView


enum TensorError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid contraction, unrepresentable result or nonfinite computation."""

    case invalid_axis
    case duplicate_axis
    case incompatible_shapes
    case size_overflow
    case nonfinite_input
    case arithmetic_failure


struct _Axes[rank: Int](Movable):
    # One common coordinate system with independent strides. A free
    # axis has a zero step in the operand that does not own it.
    var size: Array[Int, Self.rank]
    var left: Array[Int, Self.rank]
    var right: Array[Int, Self.rank]

    def __init__(out self):
        self.size = Array[Int, Self.rank](fill=1)
        self.left = Array[Int, Self.rank](fill=0)
        self.right = Array[Int, Self.rank](fill=0)

    def set(mut self, i: Int, n: Int, a: Int, b: Int):
        self.size[i] = n
        self.left[i] = a
        self.right[i] = b

    def count(self) raises TensorError -> Int:
        for n in self.size:
            if not n:
                return 0
        var result = 1
        for n in self.size:
            if n > Int.max // 8 // result:
                raise TensorError.size_overflow
            result *= n
        return result

    @inline(.always)
    def advance(
        self,
        mut point: Array[Int, Self.rank],
        mut a: Int,
        mut b: Int,
        limit: Int,
    ):
        # A carry only undoes an offset already taken to reach this
        # point. Do not step past the last index of a strided axis.
        for i in range(limit - 1, -1, -1):
            if point[i] + 1 < self.size[i]:
                point[i] += 1
                a += self.left[i]
                b += self.right[i]
                break
            a -= point[i] * self.left[i]
            b -= point[i] * self.right[i]
            point[i] = 0


def _check_axis(axis: Int, rank: Int) raises TensorError:
    if axis < 0 or axis >= rank:
        raise TensorError.invalid_axis


@inline(.always)
def _load[
    w: Int
](src: ImmSpan[Float64, _], base: Int, step: Int) -> SIMD[DType.float64, w]:
    comptime if w == 1:
        return src[base]
    else:
        if step == 0:
            return SIMD[DType.float64, w](src[base])
        if step == 1:
            # SAFETY: the innermost output run has at least w cells
            # left and these input cells are consecutive.
            return src.unsafe_ptr().unsafe_load[width=w](base)
        var group = SIMD[DType.float64, w]()
        comptime for lane in range(w):
            group[lane] = src[base + lane * step]
        return group


def _classify[
    k: Int
](
    axes: _Axes[k],
    terms: Int,
    a: ImmSpan[Float64, _],
    var x: Int,
    b: ImmSpan[Float64, _],
    var y: Int,
) -> TensorError:
    # Nonfinite factors cannot give a finite FMA sum. Inspect only
    # the first failing output to preserve scalar error precedence.
    var cursor = Array[Int, k](fill=0)
    for i in range(terms):
        if not isfinite(a[x]) or not isfinite(b[y]):
            return TensorError.nonfinite_input
        if i + 1 < terms:
            axes.advance(cursor, x, y, k)
    return TensorError.arithmetic_failure


@inline(.always)
def _dot[
    shared: Int, //, w: Int, outer: Bool
](
    inner: _Axes[shared],
    terms: Int,
    a: ImmSpan[Float64, _],
    start: Int,
    sa: Int,
    b: ImmSpan[Float64, _],
    other: Int,
    sb: Int,
) raises TensorError -> SIMD[DType.float64, w]:
    var total = SIMD[DType.float64, w](0)
    comptime if outer:
        total = _load[w](a, start, sa) * _load[w](b, other, sb)
    else:
        var x = start
        var y = other
        var cursor = Array[Int, shared](fill=0)
        comptime last = shared - 1
        var run = inner.size[last]
        var blocks = terms // run
        for block in range(blocks):
            for k in range(run):
                var u = _load[w](a, x + k * inner.left[last], sa)
                var v = _load[w](b, y + k * inner.right[last], sb)
                total = u.fma(v, total)
            if block + 1 < blocks:
                inner.advance(cursor, x, y, last)
    if not isfinite(total).reduce_and():
        for lane in range(w):
            if not isfinite(total[lane]):
                raise _classify(
                    inner, terms, a, start + lane * sa, b, other + lane * sb
                )
    return total


def _compute[
    rank: Int, shared: Int, //, width: Int, outer: Bool = False
](
    free: _Axes[rank],
    inner: _Axes[shared],
    a: ImmSpan[Float64, _],
    var start: Int,
    b: ImmSpan[Float64, _],
    var other: Int,
) raises TensorError -> MultiArray[Float64, rank]:
    comptime assert width in (1, 2, 4, 8, 16), "invalid contraction width"
    var count = free.count()
    var terms = inner.count() if count else 0
    var data: List[Float64]
    if not terms:
        data = List[Float64](length=count, fill=0)
    else:
        # SAFETY: Float64 is trivially destructible. On an error no partial
        # list escapes. On success each row initializes a disjoint interval.
        data = List[Float64](unsafe_uninit_length=count)
        var point = Array[Int, rank](fill=0)
        # Combine adjacent free axes when both addresses follow a
        # constant step. Skip unused singleton strides. The distance
        # across a live run is at most the length of the source span.
        var last = rank
        var row = 1
        var sa = 0
        var sb = 0
        while last > 0:
            var i = last - 1
            if free.size[i] > 1:
                if row == 1:
                    sa = free.left[i]
                    sb = free.right[i]
                elif sa * row != free.left[i] or sb * row != free.right[i]:
                    break
                row *= free.size[i]
            last -= 1
        var pos = 0
        while pos < count:
            var j = 0
            comptime if width > 1:
                while j <= row - width:
                    var group = _dot[width, outer](
                        inner,
                        terms,
                        a,
                        start + j * sa,
                        sa,
                        b,
                        other + j * sb,
                        sb,
                    )
                    # SAFETY: a full group fits inside this output row.
                    data.unsafe_ptr().unsafe_store[width=width](pos + j, group)
                    j += width
            while j < row:
                var cell = _dot[1, outer](
                    inner, terms, a, start + j * sa, sa, b, other + j * sb, sb
                )
                data.unsafe_ptr().unsafe_offset(pos + j).unsafe_write(cell)
                j += 1
            pos += row
            if pos < count:
                free.advance(point, start, other, last)
    try:
        return MultiArray[Float64, rank](free.size, data^)
    except:
        raise TensorError.size_overflow


def tensor_outer[
    p: Int, q: Int, //, width: Int = 1
](
    a: TensorView[Float64, p, _], b: TensorView[Float64, q, _]
) raises TensorError -> MultiArray[Float64, p + q] __accesses(
    imm a.origin, imm b.origin
):
    """Return all pairwise products in left then right axis order.

    Borrow the inputs, allowing aliases. Return independent dense storage.
    Empty output reads no cells. O(p+q) metadata and O(1) work per
    output at fixed ranks. Require finite operands and products.
    """
    var free = _Axes[p + q]()
    for i in range(p):
        free.set(i, a._layout.shape[i], a._layout.step[i], 0)
    for i in range(q):
        free.set(p + i, b._layout.shape[i], 0, b._layout.step[i])
    return _compute[width, True](
        free,
        _Axes[1](),
        a._data.as_imm(),
        a._layout.base,
        b._data.as_imm(),
        b._layout.base,
    )


def tensor_times_vector[
    p: Int, //, width: Int = 1
](
    a: TensorView[Float64, p, _], axis: Int, x: ImmSpan[Float64, _]
) raises TensorError -> MultiArray[Float64, max(1, p - 1)] __accesses(
    imm a.origin, imm x.origin
):
    """Contract axis with x and retain the other axes in order.

    A vector dot product gives shape [1]. A zero-length sum is +0.
    For n output cells and k terms take O(n(k+1)+1) time at fixed
    rank and O(p) scratch. Borrow all inputs and own the result.
    """
    _check_axis(axis, p)
    if a._layout.shape[axis] != len(x):
        raise TensorError.incompatible_shapes
    var free = _Axes[max(1, p - 1)]()
    var inner = _Axes[1]()
    inner.set(0, len(x), a._layout.step[axis], 1)
    var pos = 0
    for i in range(p):
        if i != axis:
            free.set(pos, a._layout.shape[i], a._layout.step[i], 0)
            pos += 1
    return _compute[width](free, inner, a._data.as_imm(), a._layout.base, x, 0)


def tensor_times_matrix[
    p: Int, //, width: Int = 1
](
    a: TensorView[Float64, p, _], axis: Int, m: MatrixView[Float64, _]
) raises TensorError -> MultiArray[Float64, p] __accesses(
    imm a.origin, imm m.origin
):
    """Apply m to axis. Replace its length by m.rows() in the same position.

    Require m.cols() equal to the old length. Accept signed matrix strides.
    O(n(k+1)+1) time for n outputs and k columns at fixed rank, with
    O(p) scratch. Read no cells for empty outputs or zero columns.
    """
    _check_axis(axis, p)
    if a._layout.shape[axis] != m.cols():
        raise TensorError.incompatible_shapes
    var free = _Axes[p]()
    var inner = _Axes[1]()
    inner.set(0, m.cols(), a._layout.step[axis], m.col_stride())
    for i in range(p):
        if i == axis:
            free.set(i, m.rows(), 0, m.row_stride())
        else:
            free.set(i, a._layout.shape[i], a._layout.step[i], 0)
    return _compute[width](
        free,
        inner,
        a._data.as_imm(),
        a._layout.base,
        m._data.as_imm(),
        m._offset,
    )


def tensor_contract[
    p: Int, q: Int, k: Int, //, width: Int = 1
](
    a: TensorView[Float64, p, _],
    b: TensorView[Float64, q, _],
    left_axes: Array[Int, k],
    right_axes: Array[Int, k],
) raises TensorError -> MultiArray[Float64, max(1, p + q - 2 * k)] __accesses(
    imm a.origin, imm b.origin
):
    """Sum over k pairs of distinct axes of equal extents.

    List surviving axes of a first and those of b second. A full
    contraction gives shape [1]. Use the given pair order with the last
    pair fastest. The sum starts at +0 and uses fused multiply-add.
    Return dense owned storage. O(p+q) scratch and O(n(t+1)+1) time
    for n outputs and t terms per sum at fixed ranks.
    """
    comptime assert 1 <= k <= min(p, q), "invalid number of contraction axes"
    var free = _Axes[max(1, p + q - 2 * k)]()
    var inner = _Axes[k]()
    var left = Array[Bool, p](fill=False)
    var right = Array[Bool, q](fill=False)
    for i in range(k):
        var l = left_axes[i]
        var r = right_axes[i]
        _check_axis(l, p)
        _check_axis(r, q)
        if left[l] or right[r]:
            raise TensorError.duplicate_axis
        left[l] = True
        right[r] = True
        if a._layout.shape[l] != b._layout.shape[r]:
            raise TensorError.incompatible_shapes
        inner.set(i, a._layout.shape[l], a._layout.step[l], b._layout.step[r])
    var pos = 0
    for i in range(p):
        if not left[i]:
            free.set(pos, a._layout.shape[i], a._layout.step[i], 0)
            pos += 1
    for i in range(q):
        if not right[i]:
            free.set(pos, b._layout.shape[i], 0, b._layout.step[i])
            pos += 1
    return _compute[width](
        free,
        inner,
        a._data.as_imm(),
        a._layout.base,
        b._data.as_imm(),
        b._layout.base,
    )
