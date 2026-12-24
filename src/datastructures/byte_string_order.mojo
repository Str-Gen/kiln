"""Stable iterative MSD radix ordering of arbitrary byte strings."""

from std.bit import count_trailing_zeros
from std.collections import Array, ImmSpan
from std.sys import simd_width_of
from ._lane_mask import _lane_mask


trait ByteStringKeys(Sized):
    """Random access to immutable variable-length byte keys.

    Keep the number of keys, each length and each byte fixed during
    ordering. Supply O(1) counts and O(width) or better block access.
    """

    def byte_count(self, index: Int) -> Int:
        """Return the nonnegative length of a key at index in [0,len(self))."""
        ...

    def load[width: Int](self, index: Int, offset: Int) -> SIMD[.uint8, width]:
        """Return width bytes in order from a live key, without mutation.

        The caller guarantees 0 <= offset <= byte_count(index)-width.
        Support width one and the requested comparison width.
        """
        ...


@fieldwise_init
struct _ByteLists[origin: ImmOrigin](ByteStringKeys):
    var keys: ImmSpan[List[UInt8], Self.origin]

    def __len__(self) -> Int:
        return len(self.keys)

    def byte_count(self, index: Int) -> Int:
        return len(self.keys[index])

    @inline(.always)
    def load[width: Int](self, index: Int, offset: Int) -> SIMD[.uint8, width]:
        # SAFETY: the trait requires a full live group within this key.
        return self.keys[index].unsafe_ptr().unsafe_load[width=width](offset)


@fieldwise_init
struct _TextKeys[origin: ImmOrigin](ByteStringKeys):
    var keys: ImmSpan[String, Self.origin]

    def __len__(self) -> Int:
        return len(self.keys)

    def byte_count(self, index: Int) -> Int:
        return len(self.keys[index].as_bytes())

    @inline(.always)
    def load[width: Int](self, index: Int, offset: Int) -> SIMD[.uint8, width]:
        # SAFETY: offset and width stay inside the UTF-8 byte view.
        return (
            self.keys[index]
            .as_bytes()
            .unsafe_ptr()
            .unsafe_load[width=width](offset)
        )


@fieldwise_init
struct _Frame(ImplicitlyCopyable):
    var first: Int
    var stop: Int
    var depth: Int


def _prefix[
    width: Int
](keys: Some[ByteStringKeys], a: Int, b: Int, var i: Int, end: Int) -> Int:
    comptime if width > 1:
        while end - i >= width:
            var x = keys.load[width](a, i)
            var y = keys.load[width](b, i)
            var unequal = x.ne(y)
            if unequal.reduce_or():
                return i + Int(count_trailing_zeros(_lane_mask(unequal)))
            i += width
    while i < end and keys.load[1](a, i) == keys.load[1](b, i):
        i += 1
    return i


def _before[
    width: Int
](keys: Some[ByteStringKeys], a: Int, b: Int, depth: Int) -> Bool:
    var n = keys.byte_count(a)
    var m = keys.byte_count(b)
    var stop = min(n, m)
    var i = _prefix[width](keys, a, b, depth, stop)
    if i == stop:
        return n < m
    return keys.load[1](a, i) < keys.load[1](b, i)


@inline(.always)
def _digit(keys: Some[ByteStringKeys], index: Int, depth: Int) -> Int:
    # Only an exhausted key has digit zero. A zero byte has digit one.
    if depth == keys.byte_count(index):
        return 0
    return 1 + Int(keys.load[1](index, depth))


def _small[
    width: Int
](keys: Some[ByteStringKeys], mut order: List[Int], frame: _Frame):
    var start = frame.first
    var stop = frame.stop
    var depth = frame.depth
    for i in range(start + 1, stop):
        var v = order[i]
        var j = i
        while j > start and _before[width](keys, v, order[j - 1], depth):
            order[j] = order[j - 1]
            j -= 1
        order[j] = v


def byte_string_order[
    width: Int = simd_width_of[UInt8]()
](keys: Some[ByteStringKeys]) -> List[Int]:
    """Own stable indices in unsigned lexicographic byte order.

    Equal keys retain input order. A strict prefix sorts first.
    Empty gives empty. Borrow the table without mutation. No retained
    references. O(1+n+B) work for n keys of total byte length B and
    fixed alphabet, O(n+257) scratch. Width is 1, 8, 16, 32 or 64.
    """
    comptime assert width in (1, 8, 16, 32, 64), "invalid byte comparison width"
    var n = len(keys)
    var order = List[Int](capacity=n)
    for i in range(n):
        order.append(i)
    if n <= 16:
        _small[width](keys, order, _Frame(0, n, 0))
        return order^
    var digits = List[UInt16](length=n, fill=0)
    var scratch = List[Int](length=n, fill=0)
    var stack = List[_Frame]()
    stack.append(_Frame(0, n, 0))
    while stack:
        var frame = stack.pop()
        var start = frame.first
        var stop = frame.stop
        var depth = frame.depth
        if stop - start <= 16:
            _small[width](keys, order, frame)
            continue

        # Compress the common path. All keys agree before depth.
        var pivot = order[start]
        var limit = keys.byte_count(pivot)
        for i in range(start + 1, stop):
            if limit == depth:
                break
            var index = order[i]
            limit = _prefix[width](
                keys, pivot, index, depth, min(limit, keys.byte_count(index))
            )
        depth = limit

        var cursor = Array[Int, 257](fill=0)
        for i in range(start, stop):
            # Cache the digit while the potentially remote key is hot.
            var d = _digit(keys, order[i], depth)
            digits[i] = UInt16(d)
            cursor[d] += 1
        if cursor[0] == stop - start:
            continue
        var out = start
        for d in range(257):
            var count = cursor[d]
            cursor[d] = out
            if d and count > 1:
                stack.append(_Frame(out, out + count, depth + 1))
            out += count
        # The counted buckets own disjoint contiguous output ranges.
        # Scattering left to right preserves all ties.
        for i in range(start, stop):
            var index = order[i]
            var d = Int(digits[i])
            scratch[cursor[d]] = index
            cursor[d] += 1
        for i in range(start, stop):
            order[i] = scratch[i]
    return order^


def byte_string_order[
    width: Int = simd_width_of[UInt8]()
](keys: ImmSpan[List[UInt8], _]) -> List[Int]:
    """As byte_string_order on raw buffers, including embedded zero bytes."""
    return byte_string_order[width](_ByteLists(keys))


def byte_string_order[
    width: Int = simd_width_of[UInt8]()
](keys: ImmSpan[String, _]) -> List[Int]:
    """As byte_string_order on UTF-8 bytes with no normalization or folding."""
    return byte_string_order[width](_TextKeys(keys))
