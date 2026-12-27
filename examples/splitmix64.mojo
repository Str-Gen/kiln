from std.collections import Span
from datastructures import SplitMix64


def main():
    var engine = SplitMix64(42)
    engine.discard(1000)
    var words = List[UInt64](length=7, fill=0)
    engine.fill[4](Span(words))
    print(words)
