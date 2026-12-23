from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import Quaternion


def main() raises:
    print("variant,sample,ns,checksum")
    var a = List[Quaternion](capacity=256)
    var b = List[Quaternion](capacity=256)
    var a2 = List[Quaternion](capacity=256)
    var b2 = List[Quaternion](capacity=256)
    for seed in range(256):
        a.append(
            Quaternion(
                Float64(seed % 5 + 1),
                Float64(seed % 7 - 3) / 4,
                Float64(seed % 3 - 1),
                Float64(seed % 11 - 5) / 2,
            )
        )
        b.append(
            Quaternion(
                Float64(seed % 13 - 6),
                Float64(seed % 3 - 1) / 2,
                Float64(seed % 7 - 3),
                Float64(seed % 5 - 2) / 4,
            )
        )
        var u = a[seed]
        var v = b[seed]
        a2.append(Quaternion(u.w * 0.1, u.x * 0.3, u.y * 0.7, u.z * 0.9))
        b2.append(Quaternion(v.w * 0.9, v.x * 0.7, v.y * 0.3, v.z * 0.1))
    for variant in range(3):
        for sample in range(-2, 7):
            var checksum = Float64(0)
            var start = perf_counter_ns()
            for i in range(4096):
                var index = black_box(i % 256)
                var r: Quaternion
                if variant == 0:
                    r = a[index].hamilton_product(b[index])
                elif variant == 1:
                    r = a[index].inverse()
                else:
                    r = a2[index].hamilton_product(b2[index])
                checksum += r.w + r.x + r.y + r.z
            var elapsed = perf_counter_ns() - start
            keep(checksum)
            if sample >= 0:
                print(
                    variant, sample, Float64(elapsed) / 4096, checksum, sep=","
                )
