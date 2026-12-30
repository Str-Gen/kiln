"""Count or write membership flags on hot, shifted address batches."""
from std.benchmark import keep
from std.collections import ImmSpan, MutSpan
from std.testing import assert_equal
from datastructures import IPv4Address, IPv6Address, IPv4Network, IPv6Network
from value_timing import header, measure


def _case[
    mode: Int, w: Int
](n: Int, left: ImmSpan[IPv4Address, _], right: ImmSpan[IPv6Address, _]) raises:
    var a = IPv4Network(IPv4Address(0xC00002FF), 19)
    var b = IPv6Network(IPv6Address.from_ipv4(IPv4Address(0xC00002FF)), 73)
    var buf = List[UInt8](length=n + 2, fill=7)
    var output = MutSpan(buf)[1 : n + 1]

    def run() {a, b, left, right, mut output} -> UInt64:
        comptime if mode == 0:
            return UInt64(a.count_matches[w](left))
        elif mode == 1:
            return UInt64(b.count_matches[w](right))
        else:
            var count: Int
            comptime if mode == 2:
                count = a.matches_into[w](left, output)
            else:
                count = b.matches_into[w](right, output)
            keep(output)
            var h = UInt64(count) * 257 + UInt64(output[0])
            h = h * 257 + UInt64(output[count // 2])
            return h * 257 + UInt64(output[count - 1])

    var value = run()
    var hits = 0
    for i in range(n):
        var bit = (41 * i + 73) % 128
        var yes = bit % 32 >= 19 if mode % 2 == 0 else bit >= 73
        hits += Int(yes)
        comptime if mode >= 2:
            assert_equal(output[i], UInt8(yes))
    comptime if mode < 2:
        assert_equal(value, UInt64(hits))
    var reps = max(2, 32768 // n)
    for sample in range(-2, 7):
        measure(mode, n, w, sample, run, repetitions=reps)


def main() raises:
    header()
    for n in [7, 65, 4099, 65539]:
        var a = IPv4Address(0xC00002FF)
        var b = IPv6Address.from_ipv4(a)
        var v = List[IPv4Address](capacity=n + 1)
        var u = List[IPv6Address](capacity=n + 1)
        v.append(a)
        u.append(b)
        for i in range(n):
            var bit = (41 * i + 73) % 128
            v.append(
                IPv4Address(a.value ^ (UInt32(1) << UInt32(31 - bit % 32)))
            )
            var y = b.octets()
            y[bit // 8] ^= UInt8(128) >> UInt8(bit % 8)
            u.append(IPv6Address(y))
        comptime for mode in range(4):
            comptime for w in [1, 2, 4, 8, 16]:
                _case[mode, w](n, ImmSpan(v)[1:], ImmSpan(u)[1:])
