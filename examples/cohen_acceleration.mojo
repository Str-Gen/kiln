"""Estimate log(2) from the first 22 alternating harmonic magnitudes."""
from datastructures import cohen_acceleration, cohen_acceleration_columns


def main() raises:
    var terms = List[Float64]()
    for i in range(22):
        terms.append(1 / Float64(i + 1))
    print(cohen_acceleration[22, 4](terms))

    var table = List[Float64]()
    for i in range(22):
        table.append(terms[i])
        table.append(1 / Float64(2 * i + 1))
    # Each row holds the next magnitudes for log(2) and atan(1).
    var estimates = cohen_acceleration_columns[22, 2](table)
    print(estimates[0], estimates[1])
