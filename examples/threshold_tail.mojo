"""Count hot days and inspect the original readings above a fixed cutoff."""
from datastructures import ThresholdTail


def main() raises:
    var readings: List[Float64] = [29, 33, 30, 31, 33, 28, 30]
    var hot = ThresholdTail(30)
    hot.update_all[4](readings)
    print(len(hot), "of", hot.count(), "days above", hot.threshold())
    print("rate", hot.rate())
    for x in hot.select[4](readings):
        print(x)
