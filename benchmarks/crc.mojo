"""Measure streaming CRC and checksums of consecutive independent records."""

from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import CRC, CRCModel, CRC32, CRC64ECMA


def _sample[
    M: CRCModel, width: Int
](data: ImmSpan[UInt8, _], size: Int, sample: Int) raises:
    comptime C = CRC[M]
    var checksum = UInt64(0)
    var start = perf_counter_ns()
    comptime if width == 0:
        var stream = C()
        stream.update(data)
        checksum = stream.checksum()
    else:
        var sums = C.checksums[width](data, size)
        for value in sums:
            checksum += value
    keep(checksum)
    var elapsed = perf_counter_ns() - start
    if sample >= 0:
        print(
            M.bits,
            size,
            width,
            sample,
            Float64(elapsed) / Float64(len(data)),
            checksum,
            sep=",",
        )


def _panel[M: CRCModel](data: ImmSpan[UInt8, _]) raises:
    for sample in range(-2, 7):
        _sample[M, 0](data, 0, sample)
        for size in [4, 16, 63, 512, 4096]:
            comptime for width in [1, 2, 4, 8, 16]:
                _sample[M, width](data, size, sample)


def main() raises:
    print("bits,size,width,sample,ns,checksum")
    var state = black_box(UInt64(20261223))
    var bytes = List[UInt8](capacity=262148)
    for _ in range(262148):
        state = state * 6364136223846793005 + 1442695040888963407
        bytes.append(UInt8(state >> 56))
    var data = bytes[1:]
    _panel[CRC32.M](data)
    _panel[CRC64ECMA.M](data)
