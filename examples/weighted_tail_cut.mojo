from datastructures import WeightedTailStats


def main() raises:
    var requests = WeightedTailStats(3, upper=True)
    requests.update(20, 2)
    requests.update(80, 1)
    requests.update(20, 4)
    requests.update(10, 1)
    var fixed = requests.snapshot()
    var cut = fixed.cut(0.75)
    print(cut.value, cut.weight, cut.index, cut.rank)
    print(fixed.quantile(0.875))
