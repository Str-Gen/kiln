"""Shared checked element addressing for fixed-rank arrays."""

from std.collections import Array
from std.sys import size_of


enum ArrayError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid array shape, storage request, coordinate or view transform."""

    case invalid_shape
    case storage_bounds
    case index_out_of_bounds
    case invalid_permutation
    case invalid_step


@fieldwise_init
struct _ArrayLayout[rank: Int](Copyable, Movable):
    var shape: Array[Int, Self.rank]
    var step: Array[Int, Self.rank]
    var count: Int
    var base: Int

    def __init__(
        out self, shape: Array[Int, Self.rank], padding: Int, limit: Int
    ) raises ArrayError:
        comptime assert Self.rank > 0, "array rank must be positive"
        if padding < 0:
            raise ArrayError.invalid_shape
        var empty = False
        for n in shape:
            if n < 0:
                raise ArrayError.invalid_shape
            empty |= n == 0
        self.shape = shape.copy()
        self.step = Array[Int, Self.rank](fill=0)
        self.count = 0
        self.base = 0
        if empty:
            return

        comptime last = Self.rank - 1
        if padding > limit - shape[last]:
            raise ArrayError.storage_bounds
        var pitch = shape[last] + padding
        var span = pitch
        self.count = shape[last]
        self.step[last] = 1
        for i in range(last - 1, -1, -1):
            if span > limit // shape[i]:
                raise ArrayError.storage_bounds
            self.step[i] = span
            span *= shape[i]
            self.count *= shape[i]

    def storage_count(self, padding: Int) -> Int:
        # Only for a newly constructed layout. The full padded product
        # was checked before multiplication, including the final row.
        if self.count == 0:
            return 0
        comptime if Self.rank <= 1:
            return self.count + padding
        else:
            return self.shape[0] * self.step[0]

    def extent(self, axis: Int) raises ArrayError -> Int:
        if axis < 0 or axis >= Self.rank:
            raise ArrayError.index_out_of_bounds
        return self.shape[axis]

    @inline(.always)
    def offset(self, p: Array[Int, Self.rank]) raises ArrayError -> Int:
        var index = self.base
        for i in range(Self.rank):
            if p[i] < 0 or p[i] >= self.shape[i]:
                raise ArrayError.index_out_of_bounds
            index += self.step[i] * p[i]
        return index

    def offsets[
        width: SIMDLength, //
    ](self, p: Array[SIMD[.int, width], Self.rank]) raises ArrayError -> SIMD[
        .int, width
    ]:
        comptime assert Int(width) in (1, 2, 4, 8, 16), "invalid index width"
        var index = SIMD[.int, width](self.base)
        for i in range(Self.rank):
            var v = p[i]
            if (v.lt(0) | v.ge(self.shape[i])).reduce_or():
                raise ArrayError.index_out_of_bounds
            index += v * self.step[i]
        return index

    def sliced[
        signed_steps: Bool
    ](
        self,
        bases: Array[Int, Self.rank],
        start: Array[Int, Self.rank],
        counts: Array[Int, Self.rank],
        steps: Array[Int, Self.rank],
    ) raises ArrayError -> Self:
        # bases are checked labels for this shape. Validate every axis
        # even when another axis has no selected elements.
        var empty = False
        for i in range(Self.rank):
            var n = self.shape[i]
            var b = bases[i]
            var s = steps[i]
            if s == 0 or (not signed_steps and s < 0):
                raise ArrayError.invalid_step
            if counts[i] < 0:
                raise ArrayError.invalid_shape
            if start[i] < b:
                raise ArrayError.index_out_of_bounds
            if counts[i] == 0:
                # The exclusive endpoint need not be representable.
                if b <= Int.max - n and start[i] > b + n:
                    raise ArrayError.index_out_of_bounds
                empty = True
                continue
            if n == 0 or start[i] > b + (n - 1):
                raise ArrayError.index_out_of_bounds
            if counts[i] > 1:
                # Bound the step before forming a displacement. This
                # comparison never needs the magnitude of Int.min.
                var p = start[i] - b
                var hops = counts[i] - 1
                if s < 0:
                    if s < -(p // hops):
                        raise ArrayError.index_out_of_bounds
                elif s > (n - 1 - p) // hops:
                    raise ArrayError.index_out_of_bounds

        var v = self.copy()
        v.count = 0 if empty else 1
        for i in range(Self.rank):
            v.shape[i] = counts[i]
            v.count *= counts[i]
            if not empty:
                v.base += (start[i] - bases[i]) * self.step[i]
            # A used step is a difference of two live span indices.
            v.step[i] = (
                self.step[i] * steps[i] if not empty and counts[i] > 1 else 0
            )
        return v^


def _element_limit[T: AnyType]() -> Int:
    return Int.max // max(1, size_of[T]())
