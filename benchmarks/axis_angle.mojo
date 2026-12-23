from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import FixedVectorView, rotation_quaternion


def main() raises:
    print("sample,ns,checksum")
    var axes = List[Array[Float64, 3]](capacity=256)
    var angles = List[Float64](capacity=256)
    for seed in range(256):
        var axis: Array[Float64, 3] = [
            Float64(seed % 5 + 1),
            Float64(seed % 7 - 3),
            Float64(seed % 11 - 5),
        ]
        axes.append(axis^)
        angles.append(Float64(seed - 128) * 0.125)
    for sample in range(-2, 7):
        var checksum = Float64(0)
        var start = perf_counter_ns()
        for i in range(4096):
            var index = black_box(i % 256)
            var q = rotation_quaternion(
                FixedVectorView(axes[index]), angles[index]
            )
            checksum += q.w + q.x + q.y + q.z
        var elapsed = perf_counter_ns() - start
        keep(checksum)
        if sample >= 0:
            print(sample, Float64(elapsed) / 4096, checksum, sep=",")
