"""Group names by length and preserve order within each group."""

from datastructures import OrderedSplitters, SampleOrder


struct Length(SampleOrder):
    comptime Key = Int

    @staticmethod
    def less(a: Int, b: Int) -> Bool:
        return a > b


def size(name: String) -> Int:
    return name.byte_length()


def main() raises:
    var cuts = [5, 3]
    var names: List[String] = ["Ava", "Maya", "Isabella", "Leo", "Noah"]
    var plan = OrderedSplitters[Length](cuts=cuts)
    print(plan.scatter(names, key=size))
    print(names)
