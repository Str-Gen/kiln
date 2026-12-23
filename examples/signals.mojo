"""Chunked signal processing with explicit boundary samples."""

from datastructures import FIRFilter


def main() raises:
    var taps: List[Float64] = [0.25, 0.5, 0.25]
    var before: List[Float64] = [0, 0]
    var samples: List[Float64] = [1, 0, 0, 0]
    var fir = FIRFilter(taps, before)
    print("FIR", fir.feed(samples[:1]), fir.feed(samples[1:]))
    print("History", fir.history())
