from datastructures import TailStats


def main() raises:
    var latency = TailStats(10, upper=True)
    for i in range(100):
        latency.update(Float64((i * 37) % 100))
    var report = latency.snapshot()
    print(report.quantile(0.9375))
