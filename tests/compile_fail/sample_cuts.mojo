"""A borrowed cut cannot outlive its splitter table."""
from datastructures import SampleSplitters


def main() raises:
    var data = [1, 3, 5]
    var table = SampleSplitters[Int](data, 2)
    var cuts = table.cuts()
    table = SampleSplitters[Int](data, 1)
    print(cuts[0])
