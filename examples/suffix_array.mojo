"""Index all nonempty suffixes, including a zero byte."""

from datastructures import SuffixArray


def main() raises:
    var s = SuffixArray([2, 1, 2, 1, 0])
    for rank in range(len(s)):
        var i = s.suffix_at(rank)
        print(rank, i, s.rank_of(i))
