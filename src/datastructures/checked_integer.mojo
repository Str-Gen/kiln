"""Checked scalar and SIMD integer arithmetic with explicit division semantics."""

from std.bit import count_trailing_zeros
from std.collections import ImmSpan
from std.sys import bit_width_of, size_of
from ._wide_integer import _twice
from ._lane_mask import _lane_mask


enum CheckedOp(Equatable, ImplicitlyCopyable, Writable):
    """Select an operation at compile time. Remainders follow their quotients.
    """

    case add
    case subtract
    case multiply
    case trunc_divide
    case trunc_remainder
    case floor_divide
    case modulo


union IntegerArithmeticError(Equatable, ImplicitlyCopyable, Writable):
    """Length mismatch or the first invalid active index. Scalar index is zero.
    """

    case length_mismatch()
    case overflow(Int)
    case division_by_zero(Int)


@fieldwise_init
struct CheckedLanes[dtype: DType, width: Int](ImplicitlyCopyable):
    """Lane results and disjoint fault masks. Invalid lanes keep the left value.
    """

    var values: SIMD[Self.dtype, Self.width]
    var overflow: SIMD[.bool, Self.width]
    var division_by_zero: SIMD[.bool, Self.width]

    @inline(.always)
    def _check(self, offset: Int) raises IntegerArithmeticError:
        var failed = self.overflow | self.division_by_zero
        if failed.reduce_or():
            var lane = Int(count_trailing_zeros(_lane_mask(failed)))
            if self.division_by_zero[lane]:
                raise IntegerArithmeticError.division_by_zero(offset + lane)
            raise IntegerArithmeticError.overflow(offset + lane)


@inline(.always)
def checked_lanes[
    dtype: DType, width: SIMDLength, //, op: CheckedOp
](
    lhs: SIMD[dtype, width],
    rhs: SIMD[dtype, width],
    active: SIMD[.bool, width] = SIMD[.bool, width](fill=True),
) -> CheckedLanes[dtype, width]:
    """Apply op to active lanes using fixed-width integer semantics.

    Use signed or unsigned 8, 16, 32 or 64 bit lanes and width
    1, 2, 4, 8 or 16. Inactive lanes keep lhs and set no flags.
    Division truncates toward zero or floors as named. Modulo matches
    floor division. Each remainder at signed minimum by -1 is zero.
    Own the result. O(width) word operations and temporary storage.
    """
    comptime assert Int(width) in (
        1,
        2,
        4,
        8,
        16,
    ), "invalid checked integer width"
    comptime assert (
        dtype.is_integral() and 8 <= bit_width_of[dtype]() <= 64
    ), "checked integers require an 8 to 64 bit integer"
    comptime V = SIMD[dtype, width]
    comptime M = SIMD[.bool, width]
    var value: V
    var overflow = M(fill=False)
    var zero = M(fill=False)
    comptime if op == CheckedOp.add:
        value = lhs + rhs
        comptime if dtype.is_signed():
            overflow = ((value ^ lhs) & (value ^ rhs)).lt(0)
        else:
            overflow = value.lt(lhs)
    elif op == CheckedOp.subtract:
        value = lhs - rhs
        comptime if dtype.is_signed():
            overflow = ((value ^ lhs) & (lhs ^ rhs)).lt(0)
        else:
            overflow = lhs.lt(rhs)
    elif op == CheckedOp.multiply:
        comptime wide = _twice[dtype]()
        var product = lhs.cast[wide]() * rhs.cast[wide]()
        value = product.cast[dtype]()
        overflow = product.ne(value.cast[wide]())
    else:
        zero = rhs.eq(0)
        var exceptional = M(fill=False)
        comptime if dtype.is_signed():
            exceptional = lhs.eq(Scalar[dtype].min) & rhs.eq(-1)
        # Exclude both undefined operations before executing any
        # division, even in disabled lanes. A divisor of one gives
        # the right remainder for the minimum divided by -1.
        var divisor = (zero | exceptional).select(V(1), rhs)
        comptime if op == CheckedOp.trunc_divide:
            value = lhs / divisor
            overflow = exceptional
        elif op == CheckedOp.trunc_remainder:
            value = lhs - (lhs / divisor) * divisor
        elif op == CheckedOp.floor_divide:
            value = lhs // divisor
            overflow = exceptional
        else:
            value = lhs % divisor
    var valid = active & ~(zero | overflow)
    return CheckedLanes[dtype, width](
        valid.select(value, lhs), overflow & active, zero & active
    )


def checked_integer[
    dtype: DType, //, op: CheckedOp
](
    lhs: Scalar[dtype], rhs: Scalar[dtype]
) raises IntegerArithmeticError -> Scalar[dtype]:
    """Compute one checked integer operation in O(1) time and space.

    Use the same signedness, bit widths and operations as checked_lanes.
    Raise overflow or division_by_zero at index zero. No mutation.
    """
    var r = checked_lanes[op](lhs, rhs)
    r._check(0)
    return r.values


def _batch[
    dtype: DType, //, op: CheckedOp, width: Int, masked: Bool
](
    lhs: ImmSpan[Scalar[dtype], _],
    rhs: ImmSpan[Scalar[dtype], _],
    active: ImmSpan[Bool, _],
) raises IntegerArithmeticError -> List[Scalar[dtype]]:
    var n = len(lhs)
    if n != len(rhs) or (masked and n != len(active)):
        raise IntegerArithmeticError.length_mismatch()
    comptime T = Scalar[dtype]
    var result = List[T](length=n, fill=0)
    var a = lhs.unsafe_ptr()
    var b = rhs.unsafe_ptr()
    var dest = result.unsafe_ptr()
    var i = 0
    while i <= n - width:
        var live = SIMD[.bool, width](fill=True)
        comptime if masked:
            comptime for j in range(width):
                live[j] = active[i + j]
        # SAFETY: all inputs have length n. Each full group begins
        # at a scalar-aligned element and fits the owned output.
        var x = a.unsafe_load[width=width, alignment=size_of[T]()](i)
        var y = b.unsafe_load[width=width, alignment=size_of[T]()](i)
        var r = checked_lanes[op](x, y, live)
        r._check(i)
        dest.unsafe_store[width=width, alignment=size_of[T]()](i, r.values)
        i += width
    while i < n:
        if masked and not active[i]:
            result[i] = lhs[i]
        else:
            var r = checked_lanes[op](lhs[i], rhs[i])
            r._check(i)
            result[i] = r.values
        i += 1
    return result^


def checked_integers[
    dtype: DType, //, op: CheckedOp, width: Int = 1
](
    lhs: ImmSpan[Scalar[dtype], _], rhs: ImmSpan[Scalar[dtype], _]
) raises IntegerArithmeticError -> List[Scalar[dtype]]:
    """Return n checked results or raise the first arithmetic error.

    Borrow equal-length spans, including empty or overlapping ones.
    Reject mismatched lengths first. No partial result escapes. Use
    checked_lanes operations and widths. O(n) work and output with
    O(width) scratch.
    """
    var mask = List[Bool]()
    return _batch[op, width, False](lhs, rhs, mask)


def checked_integers[
    dtype: DType, //, op: CheckedOp, width: Int = 1
](
    lhs: ImmSpan[Scalar[dtype], _],
    rhs: ImmSpan[Scalar[dtype], _],
    active: ImmSpan[Bool, _],
) raises IntegerArithmeticError -> List[Scalar[dtype]]:
    """As checked_integers with an equal-length activity mask.

    Inactive rows copy lhs and cannot raise an arithmetic error.
    """
    return _batch[op, width, True](lhs, rhs, active)
