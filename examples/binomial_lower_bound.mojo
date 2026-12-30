from datastructures import BinomialObservation


def main() raises:
    var delivered = BinomialObservation(trials=100, successes=98)
    print("95% one-sided lower bound", delivered.lower_bound(0.05))
