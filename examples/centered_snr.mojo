from datastructures import CenteredSNR


def main() raises:
    var first = CenteredSNR()
    first.update(11, 12)
    var last = CenteredSNR()
    last.update(15, 14)
    first.merge(last)
    print(first.result().decibels)
