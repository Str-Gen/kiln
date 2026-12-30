from datastructures import (
    SuffixArray,
    SuffixSearchIndex,
    suffix_range,
    suffix_occurrences,
)


def main() raises:
    var s = SuffixArray([98, 97, 110, 97, 110, 97])
    var pattern: List[UInt8] = [97, 110, 97]
    var lo, hi = suffix_range(s, pattern)
    print(lo, hi)  # ranks 1 and 2
    print(suffix_occurrences(s, pattern))  # [3, 1] in suffix order
    print(suffix_occurrences(s, List[UInt8]()))  # all seven boundaries
    # Extra prefix lengths speed up long patterns.
    var fast = SuffixSearchIndex(s^)
    print(suffix_occurrences(fast, pattern))  # [3, 1]
