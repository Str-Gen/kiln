"""Deterministic data for scalar and SIMD range consumers."""

from datastructures import LanePredicate, LaneTransform, LanePairTransform


def spacing(j: Int, right: Bool = False) -> Int:
    if j < 4:
        return 1
    if j == 4:
        return 3 if right else 2
    if j == 5:
        return 2 if right else 3
    if j == 6:
        return 5 if right else 7
    return 7 if right else 17


def start(n: Int, j: Int, right: Bool = False) -> Int:
    return 1 + (n + j + Int(right)) % 3


def count(n: Int, j: Int, right: Bool = False) -> Int:
    if not right or j % 3 == 0:
        return n
    return n + 3 if j % 3 == 1 else n - n // 4


def source(n: Int, j: Int, right: Bool = False) -> List[Int]:
    var k = count(n, j, right)
    var length = start(n, j, right)
    if k:
        length += (k - 1) * spacing(j, right) + 1
    var a = List[Int](capacity=length)
    var s = UInt64(13457 + n * 37 + 527 * Int(right))
    for _ in range(length):
        s = s * 6364136223846793005 + 1442695040888963407
        a.append(Int((s >> 32) % 257) - 128)
    return a^


def threshold(j: Int) -> Int:
    if j == 1:
        return 125
    if j == 2:
        return -128
    return 129 if j == 3 else 0


@fieldwise_init
struct Choose(LanePredicate):
    comptime dtype = DType.int
    var low: Int

    def matches[w: Int](self, x: SIMD[.int, w]) -> SIMD[.bool, w]:
        return x.ge(self.low)


@fieldwise_init
struct Project(LaneTransform):
    comptime Input = DType.int
    comptime Output = DType.int
    var bias: Int

    def apply[w: Int](self, x: SIMD[.int, w]) -> SIMD[.int, w]:
        return 3 * x + self.bias


@fieldwise_init
struct Combine(LanePairTransform):
    comptime Left = DType.int
    comptime Right = DType.int
    comptime Output = DType.int
    var scale: Int

    def apply[
        w: Int
    ](self, a: SIMD[.int, w], b: SIMD[.int, w]) -> SIMD[.int, w]:
        return self.scale * a - b
