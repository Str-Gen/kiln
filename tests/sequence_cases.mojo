"""Shared numeric predicate and offset inputs for early exit tests."""
from datastructures import LanePredicate


@fieldwise_init
struct EqualsByte(LanePredicate):
    comptime dtype = DType.uint8
    var value: UInt8

    def matches[width: Int](self, x: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        return x.eq(self.value)


def flags(n: Int, pattern: Int) -> List[UInt8]:
    var a = List[UInt8](capacity=n + 2)
    a.append(247)
    for i in range(n):
        a.append(UInt8((pattern >> i) & 1))
    a.append(253)
    return a^
