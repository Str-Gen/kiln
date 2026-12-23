from datastructures import SplitIntervalSet


def main() raises:
    var shifts = SplitIntervalSet()
    shifts.add(8, 16)
    shifts.add(12, 18)
    shifts.remove(12, 12)
    for part in shifts.segments():
        print(part.low, part.high)
