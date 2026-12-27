"""Small languages recognized directly on an entire candidate slice."""
from std.collections import ImmSpan
from datastructures import ByteRange


def patterns() -> List[String]:
    return [
        "",
        "a|ab",
        "a|a*b",
        "a*",
        "(ab|b)*",
        "[ab]+c?",
        "a?b*",
        "a.*b",
        "a(b|c)?a",
        "^a+|b$",
        "(a?|b?)*",
        "[^b]*",
        "a+|a+a",
        "(a|aa)*b?",
        "(ab?)+",
    ]


def _only(v: ImmSpan[UInt8, _], c: UInt8) -> Bool:
    for x in v:
        if x != c:
            return False
    return True


def accepts(m: Int, x: ImmSpan[UInt8, _], left: Int, right: Int) -> Bool:
    var v = x[left:right]
    var n = len(v)
    var a = UInt8(97)
    var b = UInt8(98)
    var c = UInt8(99)
    match m:
        case 0:
            return n == 0
        case 1:
            return (n == 1 or (n == 2 and v[1] == b)) and v[0] == a
        case 2:
            return n > 0 and (
                (n == 1 and v[0] == a)
                or (v[n - 1] == b and _only(v[: n - 1], a))
            )
        case 3:
            return _only(v, a)
        case 4:
            for i in range(n):
                if v[i] != b and (v[i] != a or i + 1 == n or v[i + 1] != b):
                    return False
            return True
        case 5:
            var count = n - Int(n > 0 and v[n - 1] == c)
            for i in range(count):
                if v[i] != a and v[i] != b:
                    return False
            return count > 0
        case 6:
            return _only(v[Int(n > 0 and v[0] == a) :], b)
        case 7:
            return n >= 2 and v[0] == a and v[n - 1] == b
        case 8:
            return (
                (n == 2 or (n == 3 and (v[1] == b or v[1] == c)))
                and v[0] == a
                and v[n - 1] == a
            )
        case 9:
            return (left == 0 and n > 0 and _only(v, a)) or (
                right == len(x) and n == 1 and v[0] == b
            )
        case 10:
            for byte in v:
                if byte != a and byte != b:
                    return False
            return True
        case 11:
            for byte in v:
                if byte == b:
                    return False
            return True
        case 12:
            return n > 0 and _only(v, a)
        case 13:
            return _only(v[: n - Int(n > 0 and v[n - 1] == b)], a)
        case _:
            for i in range(n):
                if v[i] != a and (v[i] != b or i == 0 or v[i - 1] != a):
                    return False
            return n > 0


def word(index: Int) -> List[UInt8]:
    var x: List[UInt8] = [255]
    var k = index
    while k > 0:
        k -= 1
        x.append(UInt8(97 + k % 3))
        k //= 3
    return x^


def greedy(m: Int, x: ImmSpan[UInt8, _], start: Int) -> List[ByteRange]:
    var hits = List[ByteRange]()
    var i = start
    while i <= len(x):
        var step = 1
        for j in range(len(x), i - 1, -1):
            if accepts(m, x, i, j) and (
                j > i or not len(hits) or hits[len(hits) - 1].stop != i
            ):
                hits.append(ByteRange(i, j))
                step = max(1, j - i)
                break
        i += step
    return hits^
