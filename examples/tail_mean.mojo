from datastructures import TailStats


def main() raises:
    var readings = TailStats(3)
    for x in [4, 1, 6, 9, 2, 7]:
        readings.update(Float64(x))
    var tail = readings.snapshot()
    print(tail.mean(0.25), tail.mean(0.25, fractional=False))
