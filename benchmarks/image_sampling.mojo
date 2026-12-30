"""Time affine inversion and repeated transformed grayscale output."""

from std.benchmark import black_box, keep
from std.memory import bitcast
from std.os import abort
from datastructures import (
    GrayView,
    ImageAffine,
    GraySampler,
    NearestGray,
    BilinearGray,
    resample_gray,
)
from timing import header, measure


def _setup() raises:
    var maps = List[ImageAffine]()
    for i in range(8):
        maps.append(
            ImageAffine(Float64(i + 1), 0.25, -0.5, 1, Float64(i - 3), 0.5)
        )

    def invert(i: Int) {imm maps} -> Int:
        try:
            var m = black_box(maps[i & 7]).inverse()
            keep(m)
            var x, y = m.map(0, 0)
            return Int((bitcast[.uint64](x) ^ bitcast[.uint64](y)) & 0xFFFFFFFF)
        except:
            abort("inverse")

    measure("inverse", 8, "kiln", 1024, invert)


def _time[S: GraySampler](name: StringSpan, img: GrayView[_], m: ImageAffine):
    var cols = img.width()
    var rows = img.height()
    var n = cols * rows
    comptime for w in [1, 4, 8, 16]:

        def one(i: Int) {imm img, imm m, imm cols, imm rows, imm n} -> Int:
            try:
                var a = resample_gray[S, w](img, m, cols, rows, background=73)
                keep(a)
                return Int(a[0]) + Int(a[n // 2]) + Int(a[n - 1])
            except:
                abort("sample")

        measure(name, n, String("w", w), max(2, 32768 // n), one)


def _run(cols: Int, rows: Int) raises:
    var stride = cols + 7
    var data = List[UInt8](length=stride * (rows + 4), fill=87)
    var img = GrayView(
        Span(data), cols, rows, offset=(rows + 1) * stride + 3, stride=-stride
    )
    var s = UInt64(20261230)
    for y in range(rows):
        for x in range(cols):
            s = s * 6364136223846793005 + 1442695040888963407
            img[x, y] = UInt8(s >> 56)
    var shift = ImageAffine.translation(3, -2)
    var blend = ImageAffine.translation(0.25, 0.625)
    var shear = ImageAffine(0.875, 0.125, -0.125, 0.75, 1.5, -0.5)
    _time[NearestGray]("nearest-shift", img, shift)
    _time[BilinearGray]("linear-shift", img, shift)
    _time[NearestGray]("nearest-subpixel", img, blend)
    _time[BilinearGray]("linear-subpixel", img, blend)
    _time[NearestGray]("nearest-shear", img, shear)
    _time[BilinearGray]("linear-shear", img, shear)


def main() raises:
    header()
    _setup()
    _run(9, 5)
    _run(129, 65)
    _run(513, 257)
