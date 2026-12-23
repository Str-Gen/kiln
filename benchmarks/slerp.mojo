from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import (
    FixedVectorView,
    Quaternion,
    rotation_quaternion,
    slerp_shortest,
)


def main() raises:
    print("sample,ns,checksum")
    var a = List[Quaternion](capacity=256)
    var b = List[Quaternion](capacity=256)
    var parameters = List[Float64](capacity=256)
    for seed in range(256):
        var axis: Array[Float64, 3] = [
            Float64(seed % 5 + 1),
            Float64(seed % 7 - 3),
            Float64(seed % 11 - 5),
        ]
        a.append(rotation_quaternion(FixedVectorView(axis), 0.25))
        var second = rotation_quaternion(
            FixedVectorView(axis), 0.25 + Float64(seed % 64 + 1) * 0.07
        )
        if seed % 2:
            second = Quaternion(-second.w, -second.x, -second.y, -second.z)
        b.append(second)
        parameters.append(Float64(seed % 17) / 16)
    for sample in range(-2, 7):
        var checksum = Float64(0)
        var start = perf_counter_ns()
        for i in range(4096):
            var index = black_box(i % 256)
            var r = slerp_shortest(a[index], b[index], parameters[index])
            checksum += r.w + r.x + r.y + r.z
        var elapsed = perf_counter_ns() - start
        keep(checksum)
        if sample >= 0:
            print(sample, Float64(elapsed) / 4096, checksum, sep=",")
