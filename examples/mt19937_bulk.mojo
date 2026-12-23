from std.sys import simd_width_of
from datastructures import MT19937


def main():
    var engine = MT19937()
    var samples = Array[UInt32, 33](fill=0)
    engine.fill[simd_width_of[UInt32]()](Span(samples))
    print(samples[0], samples[32], engine.next_word())
