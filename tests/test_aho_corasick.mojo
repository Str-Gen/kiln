from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import AhoCorasick, AhoScanner, PatternMatch, KMPPattern


def _reference(
    patterns: List[List[UInt8]], text: List[UInt8]
) -> List[PatternMatch]:
    var hits = List[PatternMatch]()
    for i in range(len(patterns)):
        var kmp = KMPPattern[UInt8](patterns[i])
        for start in kmp.find_all(text):
            var end = start + len(patterns[i])
            var pos = len(hits)
            while pos:
                ref prev = hits[pos - 1]
                if prev.end < end or (prev.end == end and prev.start <= start):
                    break
                pos -= 1
            hits.insert(pos, PatternMatch(i, start, end))
    return hits^


def _same(got: List[PatternMatch], want: List[PatternMatch]) raises:
    assert_equal(len(got), len(want))
    for j in range(len(got)):
        assert_equal(got[j].pattern_id, want[j].pattern_id)
        assert_equal(got[j].start, want[j].start)
        assert_equal(got[j].end, want[j].end)


def test_all_binary_patterns_and_every_partition() raises:
    var patterns: List[List[UInt8]] = [[], [1, 0], [1, 0], []]
    for length in range(1, 5):
        for mask in range(1 << length):
            var p = List[UInt8]()
            for i in range(length):
                p.append(UInt8((mask >> i) & 1))
            patterns.append(p^)
    var machine = AhoCorasick(patterns)
    assert_equal(len(machine), 34)
    for length in range(8):
        for mask in range(1 << length):
            var text = List[UInt8]()
            for i in range(length):
                text.append(UInt8((mask >> i) & 1))
            var want = _reference(patterns, text)
            _same(machine.find_all(text), want)
            for cuts in range(1 << max(0, length - 1)):
                var scan = machine.scanner()
                var matches = scan.feed([])
                var first = 0
                for j in range(length):
                    if (cuts >> j) & 1:
                        matches.extend(scan.feed(text[first : j + 1]))
                        assert_equal(len(scan.feed([])), 0)
                        first = j + 1
                matches.extend(scan.feed(text[first:]))
                assert_equal(len(scan.feed([])), 0)
                assert_equal(scan.offset(), length)
                _same(matches, want)


def test_random_bytes_proper_suffixes_and_empty_boundaries() raises:
    var seed = UInt64(8201)
    for _ in range(128):
        var patterns: List[List[UInt8]] = [
            [255],
            [0, 255],
            [255, 0, 255],
            [255, 0, 255],
            [],
        ]
        var text = List[UInt8]()
        for _ in range(32):
            seed = seed * 6364136223846793005 + 1442695040888963407
            var x = Int(seed >> 32)
            var key = List[UInt8]()
            for i in range((x >> 12) % 11):
                key.append(UInt8((x >> (2 * i)) % 4 * 85))
            text.extend(Span(key))
            patterns.append(key^)
        var machine = AhoCorasick(patterns)
        var want = _reference(patterns, text)
        _same(machine.find_all(Span(text)), want)
        var scan = machine.scanner()
        var got = List[PatternMatch]()
        for i in range(len(text)):
            got.extend(scan.feed(text[i : i + 1]))
        _same(got, want)


def _orphan() raises -> AhoScanner:
    var local = AhoCorasick([[1, 2], [2, 3], [3], [], [1, 2, 3]])
    return local.scanner()


def test_detached_inputs_forked_streams_and_reset() raises:
    var scan = _orphan()
    var a: List[UInt8] = [1, 2]
    var first = scan.feed(a)
    a.clear()
    var clone = scan.copy()
    var patterns: List[List[UInt8]] = [[1, 2], [2, 3], [3], [], [1, 2, 3]]
    var b = first.copy()
    b.extend(scan.feed([3]))
    _same(b, _reference(patterns, [1, 2, 3]))
    first.extend(clone.feed([1, 2]))
    _same(first, _reference(patterns, [1, 2, 1, 2]))
    assert_equal(clone.offset(), 4)
    scan.reset()
    assert_equal(scan.offset(), 0)
    _same(scan.feed([]), _reference(patterns, []))
    _same(scan.feed([]), [])
    var machine = AhoCorasick(patterns)
    var want = _reference(patterns, [1, 2, 3])
    patterns.clear()
    _same(machine.find_all([1, 2, 3]), want)


def test_single_branch_failure_links_and_output_count() raises:
    var patterns = List[List[UInt8]]()
    for n in range(129):
        patterns.append(List[UInt8](length=n, fill=42))
    var m = AhoCorasick(patterns)
    var text = List[UInt8](length=513, fill=42)
    var hits = m.find_all(text)
    var seen = 0
    for end in range(514):
        for length in range(min(end, 128), -1, -1):
            ref h = hits[seen]
            assert_equal(h.pattern_id, length)
            assert_equal(h.start, end - length)
            assert_equal(h.end, end)
            seen += 1
    assert_equal(len(hits), seen)
    ref nodes = m._machine.ptr()[].nodes
    assert_equal(len(nodes), 129)
    for i in range(1, 129):
        assert_equal(nodes[i].failure, i - 1)
        assert_equal(nodes[i].output, i - 1)
        assert_equal(len(nodes[i].ids), 1)


def test_offset_limit_and_deep_iterative_dictionary() raises:
    var machine = AhoCorasick([[1, 2], []])
    var scan = machine.scanner()
    _ = scan.feed([1])
    scan._offset = Int.max - 1
    with assert_raises():
        _ = scan.feed([2, 3])
    assert_equal(scan.offset(), Int.max - 1)
    var hits = scan.feed([2])
    assert_equal(len(hits), 2)
    assert_equal(hits[0].start, Int.max - 2)
    assert_equal(hits[0].end, Int.max)
    assert_equal(hits[1].start, Int.max)
    assert_equal(len(scan.feed([])), 0)
    var none = AhoCorasick([])
    assert_equal(len(none.find_all([3, 4])), 0)
    var long = List[UInt8](length=65537, fill=0)
    long[65536] = 1
    var patterns: List[List[UInt8]] = [long.copy(), [0, 1], [1]]
    var deep = AhoCorasick(patterns)
    var input = List[UInt8](length=131072, fill=0)
    input.append(1)
    _same(deep.find_all(input), _reference(patterns, input))


def test_every_transition_byte_and_duplicate_ids() raises:
    var all = List[List[UInt8]]()
    var input = List[UInt8]()
    for i in range(256):
        var x = UInt8(255 - i)
        all.append([x])
        all.append([x, 0])
        all.append([1, x, 0])
        all.append([x])
        input.append(1)
        input.append(x)
        input.append(0)
    var machine = AhoCorasick(all)
    var copy = machine.copy()
    var want = _reference(all, input)
    var got = copy.find_all(input)
    _same(got, want)
    assert_equal(got == want, True)
    var scan = machine.scanner()
    var chunked = scan.feed(input[:4])
    chunked.extend(scan.feed(input[4:]))
    _same(chunked, want)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
