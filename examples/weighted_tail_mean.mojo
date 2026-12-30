from datastructures import WeightedTailStats


def main() raises:
    var latency = WeightedTailStats(2, upper=True)
    latency.update(200, 1)
    latency.update(80, 3)
    latency.update(10, 4)
    var fixed = latency.snapshot()
    # The upper two units reach into the row with weight three.
    # Including that entire row gives (200 + 3*80)/4 = 110.
    print(fixed.whole_mean(0.75))
    print(fixed.whole_mean(0.875))
