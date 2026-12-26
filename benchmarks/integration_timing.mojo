"""Warm, time and consume individual integrals or whole Ooura plans."""

from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import QuadratureError


def header():
    print("order,mode,width,sample,ns,checksum,work")


def measure(
    order: Int,
    mode: Int,
    width: Int,
    sample: Int,
    work: Int,
    operation: Some[def(Int) raises QuadratureError -> Float64],
) raises QuadratureError:
    var checksum = Float64(0)
    var start = perf_counter_ns()
    for i in range(work):
        var v = operation(black_box((17 * i) % 128))
        keep(v)
        checksum += abs(v) + v / 8
    keep(checksum)
    var elapsed = perf_counter_ns() - start
    if sample >= 0:
        print(
            order,
            mode,
            width,
            sample,
            Float64(elapsed) / Float64(work),
            checksum,
            work,
            sep=",",
        )
