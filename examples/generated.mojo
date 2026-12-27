from datastructures import generated, inclusive_scan, IntSum


def main() raises:
    var i = 0

    def odd() {mut i} -> Int:
        i += 2
        return i - 1

    var seq = generated(5, odd)
    print(inclusive_scan[IntSum](seq))
