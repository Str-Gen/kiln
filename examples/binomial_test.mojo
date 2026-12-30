from datastructures import Alternative, BinomialObservation


def main() raises:
    var obs = BinomialObservation(10, 8)
    print("Inclusive upper tail", obs.p_value(0.5, Alternative.greater))
    var nulls: List[Float64] = [0.4, 0.5, 0.6, 0.7, 0.8]
    print("Two-sided p-values", obs.p_values[4](nulls))
