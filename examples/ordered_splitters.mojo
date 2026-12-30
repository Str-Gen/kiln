"""Choose representative values by word length."""

from datastructures import OrderedSplitters, SampleOrder


struct ShortFirst(SampleOrder):
    comptime Key = String

    @staticmethod
    def less(a: String, b: String) -> Bool:
        return a.byte_length() < b.byte_length()


def main() raises:
    var words: List[String] = [
        String("green"),
        "red",
        "blue",
        "gold",
        "violet",
        "tan",
    ]
    var plan = OrderedSplitters[ShortFirst](words, 3)
    for word in plan.cuts():
        print(word)
