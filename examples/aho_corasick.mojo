"""Feed overlapping byte patterns across arbitrary chunk boundaries."""

from datastructures import AhoCorasick


def main() raises:
    var patterns: List[List[UInt8]] = [[1, 2, 1], [2, 1], [1, 2, 1]]
    var matcher = AhoCorasick(patterns)
    var s = matcher.scanner()
    _ = s.feed([1, 2])
    for m in s.feed([1, 2, 1]):
        print(m.pattern_id, m.start, m.end)
