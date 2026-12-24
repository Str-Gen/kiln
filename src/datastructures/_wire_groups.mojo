"""Byte shuffles for groups of packed, non-power-of-two wire fields."""

from std.collections import Array
from std.memory import ImmPointer, MutPointer
from std.sys import Endian


enum _ByteRoute(Equatable, ImplicitlyCopyable):
    case expand
    case pack
    case reverse


def _wire_map[
    n: Int, size: Int, width: Int, order: Endian, route: _ByteRoute
]() -> Array[SIMDLength, size * width]:
    # The wire group fills more than half of the native registers.
    # Join the first half-register of bytes and the last half-register.
    # The overlap is duplicated. A store writes the same byte twice
    # at each duplicated position. Neither access needs padding.
    comptime assert (
        size // 2 < n and n < size
    ), "wire field size does not match integer type"
    comptime cap = size * width
    comptime half = cap // 2
    comptime gap = (size - n) * width
    var mask = Array[SIMDLength, cap](fill=0)
    for i in range(cap):
        if route == _ByteRoute.expand:
            var rank = (
                i % size if Endian.native()
                == Endian.little else size - 1 - i % size
            )
            if rank >= n:
                # These high bytes are removed by the extension shifts.
                continue
            var digit = rank if order == Endian.little else n - 1 - rank
            var pos = i // size * n + digit
            mask[i] = pos if pos < half else pos + gap
        else:
            var pos = i if i < half else i - gap
            if route == _ByteRoute.reverse:
                var other = pos // n * n + (n - 1 - pos % n)
                mask[i] = other if other < half else other + gap
            else:
                var rank = (
                    pos % n if order == Endian.little else n - 1 - pos % n
                )
                var byte = (
                    rank if Endian.native()
                    == Endian.little else size - 1 - rank
                )
                mask[i] = pos // n * size + byte
    return mask^


@inline(.always)
def _load_packed[
    n: Int, size: Int, width: Int, order: Endian, route: _ByteRoute
](p: ImmPointer[UInt8, _], i: Int) -> SIMD[.uint8, size * width]:
    comptime h = size * width // 2
    # SAFETY: the caller checked n*width live bytes starting at i.
    # Both h-byte windows fit exactly within that range.
    var first = p.unsafe_load[width=h](i)
    var last = p.unsafe_load[width=h](i + n * width - h)
    # size is 4 or 8, so the two halves contain size*width lanes.
    var joined = rebind[SIMD[.uint8, size * width]](first.join(last))
    return joined.shuffle[mask=_wire_map[n, size, width, order, route]()]()


@inline(.always)
def _write_packed[
    n: Int, size: Int, width: Int
](p: MutPointer[UInt8, _], i: Int, raw: SIMD[.uint8, size * width]):
    comptime h = size * width // 2
    # SAFETY: n*width bytes are writable at i. The pack and reverse
    # maps place identical data at the overlapping positions.
    p.unsafe_store[width=h](i, raw.slice[h]())
    p.unsafe_store[width=h](i + n * width - h, raw.slice[h, offset=h]())
