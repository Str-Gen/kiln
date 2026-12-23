from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import (
    FixedVectorView,
    Quaternion,
    rotation_quaternion,
    rotate_vector,
)


def main() raises:
    print("sample,ns,checksum")
    var rotations = List[Quaternion](capacity=256)
    var vectors = List[Array[Float64, 3]](capacity=256)
    for seed in range(256):
        var axis: Array[Float64, 3] = [
            Float64(seed % 5 + 1),
            Float64(seed % 7 - 3),
            Float64(seed % 11 - 5),
        ]
        var v: Array[Float64, 3] = [
            Float64(seed % 7 - 3),
            Float64(seed % 13 - 6),
            Float64(seed % 5 - 2),
        ]
        rotations.append(
            rotation_quaternion(
                FixedVectorView(axis), Float64(seed - 128) * 0.125
            )
        )
        vectors.append(v^)
    for sample in range(-2, 7):
        var checksum = Float64(0)
        var start = perf_counter_ns()
        for i in range(4096):
            var index = black_box(i % 256)
            var r = rotate_vector(
                rotations[index], FixedVectorView(vectors[index])
            )
            checksum += r[0] + r[1] + r[2]
        var elapsed = perf_counter_ns() - start
        keep(checksum)
        if sample >= 0:
            print(sample, Float64(elapsed) / 4096, checksum, sep=",")
