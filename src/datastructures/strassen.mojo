"""Strassen's matrix multiplication. See docs/strassen.md."""

from std.collections import ImmSpan, MutSpan
from .dense_matrix import (
    MatrixError,
    MatrixView,
    _TILE,
    _check_result,
    _panel,
    _product_size,
    _storage_size,
    matmul,
)


# Halve while every dimension exceeds this. Of 64, 128 and 256 it was the
# best compromise between scalar and vector panels.
comptime _Leaf = 128


struct _Frame(Movable):
    # Both operand sums and the product of one recursion level.
    var left: List[Float64]
    var right: List[Float64]
    var product: List[Float64]

    def __init__(out self, m: Int, k: Int, n: Int):
        self.left = List[Float64](length=m * k, fill=0)
        self.right = List[Float64](length=k * n, fill=0)
        self.product = List[Float64](length=m * n, fill=0)


def _pack(
    a: MatrixView[Float64, _], rows: Int, cols: Int
) raises MatrixError -> List[Float64] __accesses(imm a.origin):
    # Copy row-major, with zeros beyond the source.
    var data = List[Float64](length=_storage_size(rows, cols), fill=0)
    for i in range(a.rows()):
        for j in range(a.cols()):
            data[i * cols + j] = a._data[a._index(i, j)]
    return data^


def _add[
    width: Int
](
    x: ImmSpan[Float64, _],
    y: ImmSpan[Float64, _],
    sign: Float64,
    dst: MutSpan[Float64, _],
):
    # Store x + sign*y over equally long rows.
    var j = 0
    var p = x.unsafe_ptr()
    var q = y.unsafe_ptr()
    var out = dst.unsafe_ptr()
    while j <= len(dst) - width:
        # SAFETY: all three rows contain this group.
        var term = sign * q.unsafe_load[width=width](j)
        out.unsafe_store(j, p.unsafe_load[width=width](j) + term)
        j += width
    while j < len(dst):
        dst[j] = x[j] + sign * y[j]
        j += 1


def _add_in_place[
    width: Int
](dst: MutSpan[Float64, _], sign: Float64, y: ImmSpan[Float64, _]):
    var j = 0
    var p = dst.unsafe_ptr()
    var q = y.unsafe_ptr()
    while j <= len(dst) - width:
        # SAFETY: both rows contain this group.
        var term = sign * q.unsafe_load[width=width](j)
        p.unsafe_store(j, p.unsafe_load[width=width](j) + term)
        j += width
    while j < len(dst):
        dst[j] += sign * y[j]
        j += 1


def _padded(size: Int, levels: Int) -> Int:
    # The levels chosen by strassen add less than one part in 64.
    var unit = 1 << levels
    return (size + unit - 1) // unit * unit


def _row(
    a: MatrixView[mut=False, Float64, _], i: Int
) -> ImmSpan[Float64, a.origin]:
    # Every view past packing has unit column stride.
    var start = a._index(i, 0)
    return a._data[start : start + a.cols()]


def _combine[
    width: Int
](
    x: MatrixView[mut=False, Float64, _],
    y: MatrixView[mut=False, Float64, _],
    sign: Float64,
    mut out: List[Float64],
):
    var n = x.cols()
    for i in range(x.rows()):
        _add[width](
            _row(x, i), _row(y, i), sign, Span(out)[i * n : (i + 1) * n]
        )


struct _Target[origin: Origin[mut=True]](ImplicitlyCopyable):
    # A block of a row-major output that products are added to.
    var data: MutSpan[Float64, Self.origin]
    var offset: Int
    var pitch: Int

    def __init__(
        out self,
        data: MutSpan[Float64, Self.origin],
        offset: Int,
        pitch: Int,
    ):
        self.data = data
        self.offset = offset
        self.pitch = pitch

    def at(self, row: Int, col: Int) -> Self:
        return Self(self.data, self.offset + row * self.pitch + col, self.pitch)


def _leaf[
    width: Int
](
    a: MatrixView[mut=False, Float64, _],
    b: MatrixView[mut=False, Float64, _],
    dst: _Target[_],
):
    # The panels of matmul, adding to a block of a larger output.
    for j in range(0, b.cols(), _TILE):
        for k in range(0, a.cols(), _TILE):
            _panel[width](
                a,
                b._data,
                b._index(k, j),
                b.row_stride(),
                dst.data,
                dst.pitch,
                dst.offset + j,
                k,
                min(_TILE, b.cols() - j),
                min(_TILE, a.cols() - k),
            )


def _multiply[
    width: Int
](
    a: MatrixView[mut=False, Float64, _],
    b: MatrixView[mut=False, Float64, _],
    mut product: List[Float64],
    mut frames: List[_Frame],
) raises MatrixError:
    for i in range(len(product)):
        product[i] = 0
    var target = _Target(Span(product), 0, b.cols())
    _add_product[width](a, b, target, frames)


def _update[
    width: Int
](
    dst: _Target[_],
    sign: Float64,
    product: ImmSpan[Float64, _],
    rows: Int,
    cols: Int,
):
    for i in range(rows):
        var start = dst.offset + i * dst.pitch
        var out = dst.data[start : start + cols]
        _add_in_place[width](out, sign, product[i * cols : (i + 1) * cols])


def _add_product[
    width: Int
](
    a: MatrixView[mut=False, Float64, _],
    b: MatrixView[mut=False, Float64, _],
    dst: _Target[_],
    mut frames: List[_Frame],
) raises MatrixError:
    # Add A*B to dst, halving once per remaining frame. Dimensions are
    # multiples of 2**len(frames), so the depth is logarithmic.
    if not frames:
        _leaf[width](a, b, dst)
        return
    var frame = frames.pop()
    var m = a.rows() // 2
    var k = a.cols() // 2
    var n = b.cols() // 2
    var a11 = a.slice(0, 0, m, k)
    var a12 = a.slice(0, k, m, k)
    var a21 = a.slice(m, 0, m, k)
    var a22 = a.slice(m, k, m, k)
    var b11 = b.slice(0, 0, k, n)
    var b12 = b.slice(0, n, k, n)
    var b21 = b.slice(k, 0, k, n)
    var b22 = b.slice(k, n, k, n)
    var c11 = dst
    var c12 = dst.at(0, n)
    var c21 = dst.at(m, 0)
    var c22 = dst.at(m, n)

    # The products P1 to P7 of CLRS, fourth edition, section 4.2.
    _combine[width](b12, b22, -1, frame.right)
    _multiply[width](
        a11, MatrixView(Span(frame.right).as_imm(), k, n), frame.product, frames
    )
    _update[width](c12, 1, frame.product, m, n)
    _update[width](c22, 1, frame.product, m, n)
    _combine[width](a11, a12, 1, frame.left)
    _multiply[width](
        MatrixView(Span(frame.left).as_imm(), m, k), b22, frame.product, frames
    )
    _update[width](c11, -1, frame.product, m, n)
    _update[width](c12, 1, frame.product, m, n)
    _combine[width](a21, a22, 1, frame.left)
    _multiply[width](
        MatrixView(Span(frame.left).as_imm(), m, k), b11, frame.product, frames
    )
    _update[width](c21, 1, frame.product, m, n)
    _update[width](c22, -1, frame.product, m, n)
    _combine[width](b21, b11, -1, frame.right)
    _multiply[width](
        a22, MatrixView(Span(frame.right).as_imm(), k, n), frame.product, frames
    )
    _update[width](c11, 1, frame.product, m, n)
    _update[width](c21, 1, frame.product, m, n)
    _combine[width](a11, a22, 1, frame.left)
    _combine[width](b11, b22, 1, frame.right)
    _multiply[width](
        MatrixView(Span(frame.left).as_imm(), m, k),
        MatrixView(Span(frame.right).as_imm(), k, n),
        frame.product,
        frames,
    )
    _update[width](c11, 1, frame.product, m, n)
    _update[width](c22, 1, frame.product, m, n)
    _combine[width](a12, a22, -1, frame.left)
    _combine[width](b21, b22, 1, frame.right)
    _multiply[width](
        MatrixView(Span(frame.left).as_imm(), m, k),
        MatrixView(Span(frame.right).as_imm(), k, n),
        frame.product,
        frames,
    )
    _update[width](c11, 1, frame.product, m, n)
    _combine[width](a11, a21, -1, frame.left)
    _combine[width](b11, b12, 1, frame.right)
    _multiply[width](
        MatrixView(Span(frame.left).as_imm(), m, k),
        MatrixView(Span(frame.right).as_imm(), k, n),
        frame.product,
        frames,
    )
    _update[width](c22, -1, frame.product, m, n)
    frames.append(frame^)


def _halving_product[
    width: Int
](
    a: MatrixView[Float64, _], b: MatrixView[Float64, _], levels: Int
) raises MatrixError -> List[Float64] __accesses(imm a.origin, imm b.origin):
    # Multiply validated nonempty inputs with this many levels.
    var m = _padded(a.rows(), levels)
    var k = _padded(a.cols(), levels)
    var n = _padded(b.cols(), levels)
    var left = _pack(a, m, k)
    var right = _pack(b, k, n)
    var product = List[Float64](length=_storage_size(m, n), fill=0)
    var frames = List[_Frame](capacity=levels)
    for level in range(levels, 0, -1):
        frames.append(_Frame(m >> level, k >> level, n >> level))
    _add_product[width](
        MatrixView(Span(left).as_imm(), m, k),
        MatrixView(Span(right).as_imm(), k, n),
        _Target(Span(product), 0, n),
        frames,
    )
    # Close the gaps left by padding. Every row moves towards the front.
    var cols = b.cols()
    for i in range(a.rows()):
        for j in range(cols):
            product[i * cols + j] = product[i * n + j]
    product.shrink(a.rows() * cols)
    _check_result(product)
    return product^


def strassen[
    width: Int = 1
](
    a: MatrixView[Float64, _], b: MatrixView[Float64, _]
) raises MatrixError -> List[Float64] __accesses(imm a.origin, imm b.origin):
    """Multiply m by k and k by n views with fewer than mnk products.

    Return an owned row-major list. Validation, errors, aliasing and width
    are those of matmul. For d=min(m,k,n), take O(1+mnk d**(log2(7)-3))
    worst-case time, which is O(n**log2(7)), about n**2.81, for square
    inputs, and O(1+mk+kn+mn) scratch. If d is at most 128 the result is
    that of matmul.

    Otherwise sums are regrouped and results generally differ from matmul.
    Errors are bounded only by the largest entries of both whole inputs, so
    small results beside large entries can lose all their digits. Integer
    inputs are exact while all intermediate values stay within 2**53. An
    intermediate overflow raises arithmetic_failure, even if the product
    itself is finite. See docs/strassen.md for the bound.
    """
    _ = _product_size(a, b)
    var levels = 0
    var least = min(a.rows(), a.cols(), b.cols())
    while least > _Leaf:
        least = (least + 1) // 2
        levels += 1
    if not levels:
        return matmul[width](a, b)
    return _halving_product[width](a, b, levels)
