from std.time import perf_counter_ns
from datastructures import WallTimer


def main() raises:
    var timer = WallTimer(Int(perf_counter_ns()))
    print(timer.elapsed(Int(perf_counter_ns())))
