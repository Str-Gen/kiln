from std.testing import TestSuite, assert_equal
from std.collections import Span
from datastructures import SeedSequence


def _reference(material: List[UInt32], n: Int) -> List[UInt32]:
    var result = List[UInt32](capacity=n)
    for _ in range(n):
        result.append(UInt32(0x8B8B8B8B))
    if n == 0:
        return result^
    var offset = (n - 1) // 2
    for threshold in [7, 39, 68, 623]:
        if n >= threshold:
            offset = (
                3 if threshold
                == 7 else 5 if threshold
                == 39 else 7 if threshold
                == 68 else 11
            )
    var p = (n - offset) // 2
    var q = p + offset
    var m = max(n, len(material) + 1)
    for k in range(m + n):
        var a = k % n
        var b = (k + p) % n
        var c = (k + q) % n
        var previous = (k + n - 1) % n
        if k < m:
            var value = result[a] ^ result[b] ^ result[previous]
            var r = UInt32(1664525) * (value ^ (value >> 27))
            var extra = UInt32(a)
            if k == 0:
                extra = UInt32(len(material))
            elif k <= len(material):
                extra += material[k - 1]
            var second = r + extra
            result[b] += r
            result[c] += second
            result[a] = second
        else:
            var value = result[a] + result[b] + result[previous]
            var r = UInt32(1566083941) * (value ^ (value >> 27))
            var second = r - UInt32(a)
            result[b] ^= r
            result[c] ^= second
            result[a] = second
    return result^


def test_model_and_thresholds() raises:
    for size in [0, 1, 3, 7, 128]:
        var seed = List[UInt32](capacity=size)
        for i in range(size):
            seed.append(UInt32(i) * UInt32(2654435761) + UInt32(0x80000000))
        var seq = SeedSequence(Span(seed))
        assert_equal(len(seq), size)
        for n in [0, 1, 2, 3, 6, 7, 38, 39, 67, 68, 622, 623, 624]:
            var output = List[UInt32](capacity=n)
            for _ in range(n):
                output.append(UInt32.max)
            seq.generate(Span(output))
            var model = _reference(seed, n)
            for i in range(n):
                assert_equal(output[i], model[i])
            seq.generate(Span(output))
            for i in range(n):
                assert_equal(output[i], model[i])


def test_owned_seed() raises:
    var material: Array[UInt32, 3] = [1, 2, UInt32.max]
    var seq = SeedSequence(Span(material))
    var copy = seq.copy()
    material[1] = 0
    var a = Array[UInt32, 8](fill=0)
    var b = Array[UInt32, 8](fill=0)
    seq.generate(Span(a))
    copy.generate(Span(b))
    for i in range(8):
        assert_equal(a[i], b[i])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
