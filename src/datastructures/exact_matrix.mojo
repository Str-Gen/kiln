"""Exact minors of small fixed integer matrices by column subsets."""

from std.bit import count_trailing_zeros, pop_count
from std.builtin.rebind import rebind, rebind_var
from std.collections import Array
from .big_integer import BigInt
from .big_rational import BigRational
from .vector_matrix import MatrixRead


def _check_exact[M: MatrixRead]():
    comptime assert (
        M.rows == M.cols and 1 <= M.rows <= 8
    ), "expected square size 1 through 8"
    comptime assert (
        M.Element == Int
        or M.Element == Int64
        or M.Element == UInt64
        or M.Element == BigInt
    ), "exact matrix requires Int, Int64, UInt64 or BigInt"


trait _ExactRing:
    comptime Value: Boolable & Copyable & Deinitable

    @staticmethod
    def zero() -> Self.Value:
        ...

    @staticmethod
    def one() -> Self.Value:
        ...

    @staticmethod
    def add_product(
        mut total: Self.Value, a: Self.Value, b: Self.Value, negative: Bool
    ):
        ...


struct _WordRing(_ExactRing):
    comptime Value = Int

    @staticmethod
    def zero() -> Int:
        return 0

    @staticmethod
    def one() -> Int:
        return 1

    @staticmethod
    def add_product(mut total: Int, a: Int, b: Int, negative: Bool):
        var product = a * b
        total += -product if negative else product


struct _BigRing(_ExactRing):
    comptime Value = BigInt

    @staticmethod
    def zero() -> BigInt:
        return BigInt()

    @staticmethod
    def one() -> BigInt:
        return BigInt(1)

    @staticmethod
    def add_product(mut total: BigInt, a: BigInt, b: BigInt, negative: Bool):
        if Bool(a) and Bool(b):
            var term = a * b
            total = total - term if negative else total + term


def _word_bound(n: Int) -> Int:
    # Largest power of two B with n! B^n <= Int.max. Each prefix,
    # suffix and partial derivative groups at most n! products.
    var budget = Int.max
    for i in range(2, n + 1):
        budget //= i
    var b = 1
    while budget >= (1 << n):
        budget >>= n
        b *= 2
    return b


def _read_square[
    M: MatrixRead, //, n: Int
](matrix: M, row: Int = 0, col: Int = 0) raises -> Array[M.Element, n * n]:
    comptime assert n == M.rows or n == M.rows - 1

    def get(k: Int) raises {imm matrix, row, col} -> M.Element:
        var i = k // n
        var j = k % n
        comptime if n < M.rows:
            i += Int(i >= row)
            j += Int(j >= col)
        return matrix.read(i, j)

    return Array[M.Element, n * n](fill_with=get)


def _try_words[
    T: Copyable & Deinitable, count: Int, //, n: Int
](data: Array[T, count], mut words: Array[Int, count]) -> Bool:
    comptime if T == BigInt:
        return False
    else:
        comptime limit = _word_bound(n)
        for k in range(count):
            comptime if T == UInt64:
                var u = rebind[UInt64](data[k])
                if u > UInt64(limit):
                    return False
                words[k] = Int(u)
            elif T == Int64 or T == Int:
                comptime if T == Int64:
                    words[k] = Int(rebind[Int64](data[k]))
                else:
                    words[k] = rebind[Int](data[k])
                if words[k] < -limit or words[k] > limit:
                    return False
        return True


def _promote[
    T: Copyable & Deinitable, count: Int
](var data: Array[T, count]) -> Array[BigInt, count]:
    comptime if T == BigInt:
        return rebind_var[Array[BigInt, count]](data^)
    else:

        def convert(i: Int) {imm data} -> BigInt:
            comptime if T == UInt64:
                return BigInt.from_unsigned(rebind[UInt64](data[i]))
            elif T == Int64:
                return BigInt(Int(rebind[Int64](data[i])))
            elif T == Int:
                return BigInt(rebind[Int](data[i]))
            else:
                # The public input constraint rejects this specialization.
                return BigInt()

        return Array[BigInt, count](fill_with=convert)


def _prefixes[
    n: Int, R: _ExactRing
](data: Array[R.Value, n * n]) -> Array[R.Value, 1 << n]:
    # D[S] uses the first |S| rows and the selected columns in order.
    # Expanding the last row gives smaller masks, already computed.
    var d = Array[R.Value, 1 << n](fill=R.zero())
    d[0] = R.one()
    for mask in range(1, 1 << n):
        var row = Int(pop_count(UInt64(mask))) - 1
        var negative = Bool(row & 1)
        var pending = mask
        var sum = R.zero()
        while pending:
            var col = Int(count_trailing_zeros(UInt64(pending)))
            var prev = mask ^ (1 << col)
            R.add_product(sum, data[row * n + col], d[prev], negative)
            negative = not negative
            pending &= pending - 1
        d[mask] = sum^
    return d^


def _det[
    T: Copyable & Deinitable, count: Int, //, n: Int
](var data: Array[T, count]) -> BigInt:
    comptime assert count == n * n
    var words = Array[Int, count](fill=0)
    if _try_words[n](data, words):
        var d = _prefixes[n, _WordRing](rebind[Array[Int, n * n]](words))
        return BigInt(d[(1 << n) - 1])
    var large = _promote(data^)
    var d = _prefixes[n, _BigRing](rebind[Array[BigInt, n * n]](large))
    var result = BigInt()
    swap(result, d[(1 << n) - 1])
    return result^


def exact_determinant[M: MatrixRead](matrix: M) raises -> BigInt:
    """Return the exact determinant of a square integer matrix, size 1–8.

    Accept Int, Int64, UInt64 or BigInt. Read each cell once in row
    order, propagating errors. No mutation or retained references.
    Singular matrices return zero. O(n*2^n) integer operations and
    O(n*n+2^n) integer storage. See docs/exact-matrix.md for bit costs.
    """
    _check_exact[M]()
    return _det[M.rows](_read_square[M.rows](matrix))


def exact_minor[M: MatrixRead](matrix: M, row: Int, col: Int) raises -> BigInt:
    """Return the determinant after omitting a zero-based row and column.

    Require the same shape and types as exact_determinant. Validate
    indices first. Read only retained cells once in row order. For
    size one return the empty determinant 1. No input mutation. Return
    an owned integer or propagate read errors. Same bounds at size n-1.
    """
    _check_exact[M]()
    if row < 0 or row >= M.rows or col < 0 or col >= M.cols:
        raise Error("minor coordinate out of bounds")
    comptime if M.rows == 1:
        return BigInt(1)
    else:
        comptime k = M.rows - 1
        return _det[k](_read_square[k](matrix, row, col))


def exact_cofactor[
    M: MatrixRead
](matrix: M, row: Int, col: Int) raises -> BigInt:
    """Return the chosen minor times (-1)^(row+col).

    Same input, ownership, read order, errors and cost as exact_minor.
    The sole cofactor of a 1-by-1 matrix is 1, including at zero.
    """
    var d = exact_minor(matrix, row, col)
    if (row + col) & 1:
        return -d
    return d^


def _cofactors[
    n: Int, R: _ExactRing, transpose: Bool
](data: Array[R.Value, n * n], prefix: Array[R.Value, 1 << n]) -> Array[
    Array[R.Value, n], n
]:
    # The derivative with respect to a cell is its signed cofactor.
    # Propagate each D[mask] coefficient to its predecessors and cells.
    var result = Array[Array[R.Value, n], n](
        fill=Array[R.Value, n](fill=R.zero())
    )
    var tail = Array[R.Value, 1 << n](fill=R.zero())
    tail[(1 << n) - 1] = R.one()
    for mask in range((1 << n) - 1, 0, -1):
        if not tail[mask]:
            continue
        var weight = R.zero()
        swap(weight, tail[mask])
        var row = Int(pop_count(UInt64(mask))) - 1
        var negative = Bool(row & 1)
        var pending = mask
        while pending:
            var col = Int(count_trailing_zeros(UInt64(pending)))
            var prev = mask ^ (1 << col)
            # Even a zero cell can have a nonzero cofactor.
            comptime if transpose:
                R.add_product(result[col][row], weight, prefix[prev], negative)
            else:
                R.add_product(result[row][col], weight, prefix[prev], negative)
            if prev:
                R.add_product(tail[prev], weight, data[row * n + col], negative)
            negative = not negative
            pending &= pending - 1
    return result^


def _table[
    M: MatrixRead, //, transpose: Bool, invertible: Bool = False
](matrix: M) raises -> Tuple[Array[Array[BigInt, M.rows], M.rows], BigInt]:
    _check_exact[M]()
    comptime n = M.rows
    comptime last = (1 << n) - 1
    var data = _read_square[n](matrix)
    var words = Array[Int, n * n](fill=0)
    if _try_words[n](data, words):
        var d = _prefixes[n, _WordRing](words)
        if invertible and not d[last]:
            raise Error("singular integer matrix")
        var table = _cofactors[n, _WordRing, transpose](words, d)

        def widen(i: Int) {imm table} -> Array[BigInt, n]:
            return Array[BigInt, n](
                fill_with=lambda (j: Int) {imm table, i}: BigInt(table[i][j])
            )

        var result = Array[Array[BigInt, n], n](fill_with=widen)
        return result^, BigInt(d[last])
    var large = _promote(data^)
    var d = _prefixes[n, _BigRing](large)
    if invertible and not d[last]:
        raise Error("singular integer matrix")
    var table = _cofactors[n, _BigRing, transpose](large, d)
    var det = BigInt()
    swap(det, d[last])
    return table^, det^


def exact_cofactors[
    M: MatrixRead
](matrix: M) raises -> Array[Array[BigInt, M.rows], M.rows]:
    """Own all signed cofactors in row order, including for singular inputs.

    Same shape, types and errors as exact_determinant. Read each cell
    once in row order without mutation. Size one returns [[1]].
    O(n*2^n) integer operations and O(n*n+2^n) stored integers.
    """
    var result, _ = _table[False](matrix)
    return result^


def exact_adjugate_and_determinant[
    M: MatrixRead
](matrix: M) raises -> Tuple[Array[Array[BigInt, M.rows], M.rows], BigInt]:
    """Own the transposed cofactor table and determinant of one snapshot.

    Read once in row order as for exact_determinant, with the same
    shape, types and errors. No mutation. Return singular results too.
    At size one return [[1]] and the sole cell. O(n*2^n) integer
    operations and O(n*n+2^n) stored integers.
    """
    return _table[True](matrix)


def exact_adjugate[
    M: MatrixRead
](matrix: M) raises -> Array[Array[BigInt, M.rows], M.rows]:
    """Own just the adjugate, with exact_adjugate_and_determinant's contract."""
    var adj, _ = exact_adjugate_and_determinant(matrix)
    return adj^


def exact_inverse[
    M: MatrixRead
](matrix: M) raises -> Array[Array[BigRational, M.rows], M.rows]:
    """Own the reduced rational inverse of a nonsingular integer matrix.

    Same shape, types and read contract as exact_determinant. Reject
    exactly zero determinants after reading the matrix once. Size one
    gives the reciprocal. No input mutation. O(n*2^n) integer operations,
    n*n rational reductions and O(n*n+2^n) stored integers.
    """
    comptime n = M.rows
    var adj, det = _table[True, True](matrix)

    def row(i: Int) raises {mut adj, imm det} -> Array[BigRational, n]:
        def cell(j: Int) raises {i, mut adj, imm det} -> BigRational:
            var num = BigInt()
            swap(num, adj[i][j])
            return BigRational(num^, det.copy())

        return Array[BigRational, n](fill_with=cell)

    return Array[Array[BigRational, n], n](fill_with=row)
