"""Shared early-exit workloads with leading and trailing guard elements."""

from datastructures import LanePredicate
from value_inputs import step


@fieldwise_init
struct Marked(LanePredicate):
    comptime dtype = DType.uint8

    def matches[width: Int](self, x: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        return x.ge(128)


def byte_flags(n: Int, mode: Int, offset: Int = 1) -> List[UInt8]:
    var a = List[UInt8](length=n + offset + 1, fill=91)
    var s = UInt64(641)
    for i in range(n):
        s = step(s)
        var hit = False
        if mode == 1:
            hit = True
        elif mode == 2:
            hit = i == n - 1
        elif mode == 3:
            hit = i == 0
        elif mode == 4:
            hit = i == 0 or i == n - 1
        elif mode == 5:
            hit = i != n // 2
        elif mode == 6:
            hit = Bool(s >> 63)
        elif mode == 7:
            hit = i < 2 * n // 3
        elif mode == 8:
            hit = i >= n // 2
        elif mode == 9:
            hit = s >> 54 == 0
        a[i + offset] = UInt8(128 | (s >> 57)) if hit else UInt8(0)
    return a^


def rank_keys(n: Int, mode: Int, offset: Int = 1) -> List[Int32]:
    var a = List[Int32](length=n + offset + 1, fill=-57)
    var s = UInt64(641)
    for i in range(n):
        s = step(s)
        var next_key = 2 * Int32(i) + Int32(s >> 63)
        if mode == 5 or mode == 7 or mode == 8:
            next_key = -next_key
        elif mode == 6:
            next_key = Int32(s >> 32)
        elif mode == 9:
            next_key = Int32(i // 5)
        a[offset + i] = next_key
    if n > 1:
        var last = offset + n - 1
        if mode == 1:
            a[offset + 1] = -1
        elif mode == 2:
            a[offset + n // 2] = -1
        elif mode == 3:
            a[last] = -1
        elif mode == 4 or mode == 8:
            a[last] = a[last - 1]
        elif mode == 7:
            a[last] = 1
    return a^
