"""Ordered prefix scans over borrowed spans or finite iterators."""

from std.bit import log2_floor
from std.collections import Array, ImmSpan
from std.iter import Iterator, StopIteration
from .monoid import IntSum, LaneMonoid, Monoid
from .transformed import _LaneKernel


@fieldwise_init
struct _Integers[origin: ImmOrigin](_LaneKernel):
    comptime Output = DType.int
    var data: ImmSpan[Int, Self.origin]

    @inline(.always)
    def run[w: Int](self, i: Int) -> SIMD[.int, w]:
        # SAFETY: _prefix_blocks only requests complete blocks.
        return self.data.unsafe_ptr().unsafe_load[width=w](i)


def _shift_indices[width: Int, shift: Int]() -> Array[SIMDLength, width]:
    var indices = Array[SIMDLength, width](fill=0)
    for i in range(width):
        indices[i] = width - shift + i
    return indices^


def _prefix_blocks[
    K: _LaneKernel, //, M: LaneMonoid, inclusive: Bool, width: Int
](kernel: K, n: Int, initial: Scalar[M.dtype]) -> List[Scalar[M.dtype]]:
    """Fold n values on demand. Require n live inputs and room for n outputs."""
    comptime assert K.Output == M.dtype, "scan output dtype must match"
    comptime assert M.Value == Scalar[M.dtype], "scan value must match dtype"
    comptime V = SIMD[M.dtype, width]
    var end = n - n % width if width > 1 else 0
    var carry = V(initial)
    var identity = V(rebind[Scalar[M.dtype]](M.identity()))
    # SAFETY: The full stores and tail initialize each fresh slot exactly
    # once. The transform and combines cannot raise or read this output.
    var result = List[Scalar[M.dtype]](unsafe_uninit_length=n)
    var dst = result.unsafe_ptr()
    comptime if width > 1:
        for i in range(0, end, width):
            var block = rebind[V](kernel.run[width](i))
            comptime for stage in range(log2_floor(width)):
                comptime shift = 1 << stage
                # The left block precedes the right block. Fill lanes
                # with no predecessor by the identity of this monoid.
                var prior = identity.shuffle[
                    mask=_shift_indices[width, shift]()
                ](block)
                block = M.combine_lanes[width](prior, block)
            var prefixes: V
            comptime if M == IntSum:
                # The carry can advance independently of the full
                # prefix vector, using a single cheap add.
                prefixes = block
                comptime if not inclusive:
                    prefixes = identity.shuffle[
                        mask=_shift_indices[width, 1]()
                    ](block)
                prefixes = M.combine_lanes[width](carry, prefixes)
                carry = M.combine_lanes[width](carry, V(block[width - 1]))
            else:
                # Reuse the full combine for costlier operations.
                var complete = M.combine_lanes[width](carry, block)
                prefixes = complete
                comptime if not inclusive:
                    prefixes = carry.shuffle[mask=_shift_indices[width, 1]()](
                        complete
                    )
                carry = V(complete[width - 1])
            # SAFETY: i + width <= end, scalar alignment is sufficient.
            dst.unsafe_store[width=width](i, prefixes)
    var acc = carry[0]
    for i in range(end, n):
        var x = rebind[Scalar[M.dtype]](kernel.run[1](i))
        var following = M.combine_lanes[1](acc, x)
        # SAFETY: i addresses the next unused tail slot.
        dst.unsafe_store(i, following if inclusive else acc)
        acc = following
    return result^


@inline(.always)
def _append_prefix[
    M: Monoid, inclusive: Bool
](mut result: List[M.Value], mut acc: M.Value, value: M.Value):
    var following = M.combine(acc, value)
    comptime if inclusive:
        result.append(following.copy())
    else:
        result.append(acc^)
    acc = following^


def _scan[
    M: Monoid, inclusive: Bool, width: Int
](values: ImmSpan[M.Value, _], var acc: M.Value) -> List[M.Value]:
    comptime assert width > 0 and (width & (width - 1)) == 0
    comptime if M == IntSum and width > 1:
        var ints = rebind[ImmSpan[Int, values.origin]](values)
        return rebind_var[List[M.Value]](
            _prefix_blocks[IntSum, inclusive, width](
                _Integers[values.origin](ints), len(ints), rebind[Int](acc)
            )
        )
    var result = List[M.Value](capacity=len(values))
    for value in values:
        _append_prefix[M, inclusive](result, acc, value)
    return result^


def inclusive_scan[
    M: Monoid, width: Int = 1
](values: ImmSpan[M.Value, _], initial: M.Value = M.identity()) -> List[
    M.Value
]:
    """Own the left folds of initial and values through each index.

    Positive power-of-two width selects IntSum blocks. Other policies
    always fold in order. Bounds assume fixed width.
    Empty input gives an empty list. No input mutation or escaping borrows.
    Require valid monoid operations and representable intermediate results.
    O(n+1) time and output, O(1) scratch for constant-cost values.
    """
    return _scan[M, True, width](values, initial.copy())


def exclusive_scan[
    M: Monoid, width: Int = 1
](values: ImmSpan[M.Value, _], initial: M.Value = M.identity()) -> List[
    M.Value
]:
    """Own the left folds of initial and values strictly before each index.

    Positive power-of-two width selects IntSum blocks. Other policies
    always fold in order. Bounds assume fixed width.
    Empty input gives an empty list. No input mutation or escaping borrows.
    Require valid monoid operations and representable results through the final
    combine. O(n+1) time and output, O(1) scratch for constant-cost values.
    """
    return _scan[M, False, width](values, initial.copy())


def _consume_scan[
    M: Monoid, inclusive: Bool, I: Iterator
](mut source: I, var acc: M.Value) -> List[M.Value] where I.Element == M.Value:
    var result = List[M.Value]()
    while True:
        try:
            var x = rebind_var[M.Value](next(source))
            _append_prefix[M, inclusive](result, acc, x)
        except StopIteration:
            break
    return result^


def inclusive_scan[
    I: Iterator, //, M: Monoid
](mut source: I, initial: M.Value = M.identity()) -> List[M.Value] where (
    I.Element == M.Value
):
    """Consume a finite iterator in order, returning prefixes through each item.

    Pull through the first StopIteration. No retained borrow or input
    buffer. Empty gives an empty list. Require a representable output
    and intermediate values. O(1+n) total work and output with O(1)
    extra storage for constant-time pulls and value operations.
    """
    return _consume_scan[M, True](source, initial.copy())


def exclusive_scan[
    I: Iterator, //, M: Monoid
](mut source: I, initial: M.Value = M.identity()) -> List[M.Value] where (
    I.Element == M.Value
):
    """Consume a finite iterator, returning prefixes before each item.

    Same costs, requirements and exhaustion as the inclusive overload.
    Compute the final combine even though it has no output position.
    """
    return _consume_scan[M, False](source, initial.copy())
