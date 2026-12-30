"""Group by price band even when several cuts name the same band."""

from datastructures import OrderedSplitters, SampleOrder


struct Band(SampleOrder):
    comptime Key = Int

    @staticmethod
    def less(a: Int, b: Int) -> Bool:
        return a // 10 < b // 10


def main() raises:
    var cuts = [19, 11, 34]
    var prices = [4, 17, 18, 21, 33, 39, 45]
    var plan = OrderedSplitters[Band](cuts=cuts)
    print(plan.bucket(15), plan.counts(prices))
