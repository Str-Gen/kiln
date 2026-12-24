"""Filter records with missing observations under three-valued logic."""

from datastructures import TriBool, TriBoolColumn


def main() raises:
    var local: List[TriBool] = [.true_value, .unknown, .false_value, .unknown]
    var ready: List[TriBool] = [
        .true_value,
        .false_value,
        .unknown,
        .true_value,
    ]
    var selected = TriBoolColumn(local).logical_and[4](TriBoolColumn(ready))
    print(selected.count(.true_value), selected.count(.unknown))
    for i in range(len(selected)):
        print(i, selected.get(i).value_or(False))
