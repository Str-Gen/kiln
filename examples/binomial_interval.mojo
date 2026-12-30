from datastructures import BinomialObservation


def main() raises:
    var lo, hi = BinomialObservation(10, 3).confidence_interval()
    print("95% interval for 3 of 10", lo, hi)
