from datastructures import SplitIntervalMap


def main() raises:
    var load = SplitIntervalMap()
    load.add(9, 17, 5)
    load.add(12, 13, -5)
    print(load.get(11), load.get(12))
