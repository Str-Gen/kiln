"""Chunked signal processing with explicit boundary samples."""

from datastructures import (
    RationalResampler,
    short_time_features,
    normalized_cross_correlation,
    FIRFilter,
)


def main() raises:
    var taps: List[Float64] = [0.25, 0.5, 0.25]
    var before: List[Float64] = [0, 0]
    var samples: List[Float64] = [1, 0, 0, 0]
    var fir = FIRFilter(taps, before)
    print("FIR", fir.feed(samples[:1]), fir.feed(samples[1:]))
    print("History", fir.history())

    var echo: List[Float64] = [0, 0, 1, 0, 0]
    var pulse: List[Float64] = [1, 0]
    print("Valid lags", normalized_cross_correlation(echo, pulse))

    var audio: List[Float64] = [1, 0, 0, -1, 1]
    for frame in short_time_features(audio, 4, 3):
        print("Frame", frame.start, frame.energy, frame.zero_crossing_rate)

    var phases: List[List[Float64]] = [[1, 0], [0.5, 0.5]]
    var previous: List[Float64] = [0]
    var converter = RationalResampler(phases, 3, previous)
    var first = converter.feed(samples[:1])
    var rest = converter.feed(samples[1:])
    print("Rate 2/3", first, rest)
