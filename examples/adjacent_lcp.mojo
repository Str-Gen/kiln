from datastructures import SuffixArray, adjacent_lcp


def main() raises:
    var word: List[UInt8] = [98, 97, 110, 97, 110, 97]
    var index = SuffixArray(word)
    print(adjacent_lcp(index))  # [0, 1, 3, 0, 0, 2]
    print(adjacent_lcp(word, [5, 3, 1, 0, 4, 2]))
