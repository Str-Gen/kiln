from datastructures import BinomialObservation


def main() raises:
    var defects = BinomialObservation(trials=100, successes=0)
    print("95% upper limit on defect probability", defects.upper_bound(0.05))
