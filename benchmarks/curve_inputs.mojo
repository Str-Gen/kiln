"""Deterministic finite control tables and sampled signals for curve drivers."""
from std.collections import Array


def control_points[d: Int](n: Int, seed: Int) -> List[Array[Float64, d]]:
    var out = List[Array[Float64, d]](capacity=n)
    for i in range(n):
        var point = Array[Float64, d](fill=0)
        point[0] = Float64(i) / 8 + Float64((i * 3 + seed) % 7) / 128
        for k in range(1, d):
            point[k] = (
                Float64(
                    (i * i * (k + 3) + i * (13 + 2 * seed) + seed * (k + 1))
                    % 67
                    - 33
                )
                / 16
            )
        out.append(point^)
    return out^


def signal(n: Int, mode: Int) -> List[Float64]:
    var out = List[Float64](capacity=n)
    for i in range(n):
        var value = Float64((3 * i * i + 17 * i + 5) % 71 - 35) / 8
        if mode == 1:
            value = -1.5 if i % 2 else 1.5
        elif mode == 2:
            value = 2.0 if i == n // 2 else 0.0
        elif mode == 3:
            value = 1.25
        out.append(value)
    return out^
