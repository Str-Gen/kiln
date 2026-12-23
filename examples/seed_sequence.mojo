from std.collections import Span
from datastructures import SeedSequence


def main():
    var material: Array[UInt32, 3] = [1, 2, 3]
    var seq = SeedSequence(Span(material))
    var words = Array[UInt32, 4](fill=0)
    seq.generate(Span(words))
    for word in words:
        print(word)
