from datastructures import SuffixArray, longest_repeated


def main() raises:
    var s = SuffixArray([98, 97, 110, 97, 110, 97])
    if case .some(hit) = longest_repeated(s):
        print(hit.first, hit.second, hit.length)  # overlapping "ana" at 1 and 3
