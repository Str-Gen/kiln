"""URI byte components. See docs/url.md."""

from std.collections import Array, ImmSpan


union URLError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid byte offsets relative to the original input or alphabet."""

    case invalid_alphabet(Int)
    case invalid_escape(Int)
    case incomplete_escape(Int)
    case length_overflow()


def _hex_digit(c: UInt8, at: Int) raises URLError -> UInt8:
    if c >= 48 and c <= 57:
        return c - 48
    var letter = c | 32
    if letter >= 97 and letter <= 102:
        return letter - 87
    raise URLError.invalid_escape(at)


def _escape(data: ImmSpan[UInt8, _], i: Int) raises URLError -> UInt8:
    # i names a percent sign. Check the first digit before the second.
    if len(data) - i < 2:
        raise URLError.incomplete_escape(i)
    var high = _hex_digit(data[i + 1], i + 1)
    if len(data) - i < 3:
        raise URLError.incomplete_escape(i)
    return (high << 4) | _hex_digit(data[i + 2], i + 2)


def percent_encode(
    data: ImmSpan[UInt8, _],
    *,
    allowed: StringSpan = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~",
) raises URLError -> List[UInt8]:
    """Encode arbitrary bytes, leaving only selected visible ASCII literal.

    Default to URI unreserved characters. Repeated entries are fine.
    Reject percent and bytes outside 33…126 even for empty data, then
    check output length fits Int. Each other byte becomes %HH, uppercase.
    No form encoding. Own the result, empty for empty input. Borrow inputs
    without mutation or retention. O(n+a+1) time for n bytes and alphabet
    length a, O(1) scratch and n to 3n output bytes. No partial result.
    """
    var safe = Array[Bool, 128](fill=False)
    var alphabet = allowed.as_bytes()
    for i in range(len(alphabet)):
        var c = alphabet[i]
        if c < 33 or c > 126 or c == 37:
            raise URLError.invalid_alphabet(i)
        safe[Int(c)] = True
    var size = len(data)
    for c in data:
        if c >= 128 or not safe[Int(c)]:
            if size > Int.max - 2:
                raise URLError.length_overflow()
            size += 2
    var digits = StringSpan("0123456789ABCDEF").as_bytes()
    var result = List[UInt8](capacity=size)
    for c in data:
        if c < 128 and safe[Int(c)]:
            result.append(c)
        else:
            result.append(37)
            result.append(digits[Int(c >> 4)])
            result.append(digits[Int(c & 15)])
    return result^


def percent_decode(data: ImmSpan[UInt8, _]) raises URLError -> List[UInt8]:
    """Decode %HH exactly once. Preserve all literal bytes including plus.

    Accept either hex case, arbitrary binary data and empty input. Report
    the first non-hex digit or the original percent on truncation. No
    partial result. Borrow without retention or mutation. O(n+1) time,
    O(1) scratch and up to n bytes of owned output capacity.
    """
    var result = List[UInt8](capacity=len(data))
    var i = 0
    while i < len(data):
        if data[i] == 37:
            result.append(_escape(data, i))
            i += 3
        else:
            result.append(data[i])
            i += 1
    return result^
