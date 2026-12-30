"""Measure checked signed views, grouped addresses and logical row copies."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.os import abort
from datastructures import IndexedTensorView, TensorView, pack_tensor
from timing import header, measure


def _width[w: Int]() -> String:
    comptime if w == 1:
        return "w1"
    elif w == 2:
        return "w2"
    elif w == 4:
        return "w4"
    elif w == 8:
        return "w8"
    else:
        return "w16"


def _pack[
    r: Int
](work: StringSpan, n: Int, view: IndexedTensorView[Int32, r, _]):
    var region = view.zero_based()
    comptime for w in [1, 2, 4, 8, 16]:

        def one(i: Int) {imm region} -> Int:
            var a = pack_tensor[w](black_box(region))
            keep(a)
            return (
                len(a)
                + Int(a[0])
                + 3 * Int(a[len(a) // 2])
                + 11 * Int(a[len(a) - 1])
            )

        measure(work, n, _width[w](), max(4, 262144 // len(region)), one)


def _addresses(n: Int, view: IndexedTensorView[Int32, 3, _]):
    var x = List[Int]()
    var y = List[Int]()
    var z = List[Int]()
    var u = UInt64(20261230)
    for _ in range(1025):
        u = u * 6364136223846793005 + 1442695040888963407
        x.append(Int(u % 7) - 3)
        y.append(Int((u >> 16) % 13) + 5)
        z.append(Int((u >> 32) % UInt64(n)) - 11)

    comptime for w in [1, 2, 4, 8, 16]:

        def one(i: Int) {imm x, imm y, imm z, imm view} -> Int:
            var sum = SIMD[.int, w](0)
            var a = black_box(x.unsafe_ptr())
            var b = black_box(y.unsafe_ptr())
            var c = black_box(z.unsafe_ptr())
            try:
                for j in range(1, 1025, w):
                    # SAFETY: the three spans each hold 1024 positions
                    # after a guard. All supported widths divide 1024.
                    var p = view.offsets(
                        [
                            a.unsafe_load[width=w](j),
                            b.unsafe_load[width=w](j),
                            c.unsafe_load[width=w](j),
                        ]
                    )
                    sum += p
            except:
                abort("invalid position")
            return Int(sum.reduce_add())

        measure("offsets", n, _width[w](), 64, one)


def _run(n: Int) raises:
    comptime backing_start = 524289
    var data = List[Int32](capacity=backing_start + 91 * n)
    for i in range(backing_start + 91 * n):
        data.append(Int32(i % 65521))
    var base = TensorView[Int32, 3, _](
        ImmSpan(data), [7, 13, n], offset=backing_start
    )
    var a = IndexedTensorView(base, [-3, 5, -11])
    var reverse = a.reversed(0).reversed(1).reversed(2)
    var k = (n + 1) // 2
    var subset = a.slice([3, 5, n - 12], [7, 13, k], [-1, 1, -2])
    var thirds = a.slice([3, 5, n - 12], [7, 13, (n + 2) // 3], [-1, 1, -3])
    var plane = subset.fixed(1, 6)

    def label(i: Int) {imm base} -> Int:
        try:
            var v = IndexedTensorView(black_box(base), [-3, 5, -11])
            keep(v)
            return len(v)
        except:
            abort("invalid bases")

    def flip(i: Int) {imm a} -> Int:
        try:
            var v = black_box(a).reversed(2)
            keep(v)
            return len(v)
        except:
            abort("invalid reversal")

    def select(i: Int) {imm a, n, k} -> Int:
        try:
            var v = black_box(a).slice([3, 5, n - 12], [7, 13, k], [-1, 1, -2])
            keep(v)
            return len(v)
        except:
            abort("invalid signed selection")

    def project(i: Int) {imm subset} -> Int:
        try:
            var v = black_box(subset).fixed(1, i % 13)
            keep(v)
            return len(v)
        except:
            abort("invalid plane")

    measure("label", n, "view", 8192, label)
    measure("flip", n, "view", 8192, flip)
    measure("select", n, "view", 8192, select)
    measure("project", n, "view", 8192, project)
    _addresses(n, reverse)
    _pack("dense", n, a)
    _pack("reverse", n, reverse)
    _pack("two", n, subset)
    _pack("three", n, thirds)
    _pack("plane", n, plane)


def main() raises:
    header()
    for n in [3, 17, 257, 4099]:
        _run(n)
