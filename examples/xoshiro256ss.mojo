from std.collections import Span
from datastructures import Xoshiro256


def main():
    var stream = Xoshiro256[1](17)
    var words = List[UInt64](length=4, fill=0)
    stream.fill_ss(Span(words))
    print(words)
