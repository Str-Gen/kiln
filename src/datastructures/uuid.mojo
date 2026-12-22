"""Canonical UUID text and bytes. See docs/records.md."""

from std.collections import Array, ImmSpan


union UUIDError(Equatable, ImplicitlyCopyable, Writable):
    """Wrong binary or text length, or the first malformed text byte offset."""

    case invalid_length()
    case invalid_character(Int)


enum UUIDVariant(Equatable, ImplicitlyCopyable, Writable):
    """Classification by the leading bits of byte eight (zero based)."""

    case ncs
    case rfc
    case microsoft
    case reserved


def _group_start(i: Int) -> Bool:
    return i == 4 or i == 6 or i == 8 or i == 10


def _digit(value: UInt8, index: Int) raises UUIDError -> UInt8:
    if value >= 48 and value <= 57:
        return value - 48
    var lower = value | 32
    if lower >= 97 and lower <= 102:
        return lower - 87
    raise UUIDError.invalid_character(index)


struct UUID(Copyable, Equatable, Movable, Writable):
    """Own 16 bytes in canonical order, including all-zero and all-one values.

    No version or variant is rejected. All operations take O(1) time and
    space including copies. Construction retains no view of its input.
    """

    var _bytes: Array[UInt8, 16]

    def __init__(out self, *, from_bytes: ImmSpan[UInt8, _]) raises UUIDError:
        """Copy exactly 16 bytes in order or raise invalid_length."""
        if len(from_bytes) != 16:
            raise UUIDError.invalid_length()
        self._bytes = {fill = 0}
        Span(self._bytes).copy_from(from_bytes)

    def __init__(out self, text: StringSpan) raises UUIDError:
        """Parse 36 ASCII bytes in 8-4-4-4-12 hex groups, accepting both cases.

        Check length first, then reject at the first incorrect byte. No
        braces, whitespace or omitted hyphens. No partial result on failure.
        """
        var input = text.as_bytes()
        if len(input) != 36:
            raise UUIDError.invalid_length()
        var bytes = Array[UInt8, 16](fill=0)
        var at = 0
        for i in range(16):
            if _group_start(i):
                if input[at] != 45:
                    raise UUIDError.invalid_character(at)
                at += 1
            var high = _digit(input[at], at)
            var low = _digit(input[at + 1], at + 1)
            bytes[i] = (high << 4) | low
            at += 2
        self._bytes = bytes^

    def __eq__(self, other: Self) -> Bool:
        """Compare all 128 bits in canonical byte order."""
        return self._bytes == other._bytes

    def to_bytes(self) -> Array[UInt8, 16]:
        """Return an independent copy in the same order as the hex pairs."""
        return self._bytes.copy()

    def version(self) -> Int:
        """Return the raw high nibble of byte six in [0,15]."""
        return Int(self._bytes[6] >> 4)

    def variant(self) -> UUIDVariant:
        """Decode byte eight prefixes 0, 10, 110 and 111 respectively."""
        var b = self._bytes[8]
        if (b & 128) == 0:
            return UUIDVariant.ncs
        if (b & 64) == 0:
            return UUIDVariant.rfc
        if (b & 32) == 0:
            return UUIDVariant.microsoft
        return UUIDVariant.reserved

    def write_to(self, mut writer: Some[Writer]):
        """Append exactly 36 lowercase ASCII bytes, including four hyphens."""
        var alphabet = StringSpan("0123456789abcdef").as_bytes()
        var output = Array[UInt8, 36](fill=45)
        var at = 0
        for i in range(16):
            if _group_start(i):
                at += 1
            var value = self._bytes[i]
            output[at] = alphabet[Int(value >> 4)]
            output[at + 1] = alphabet[Int(value & 15)]
            at += 2
        # SAFETY: only ASCII lowercase hex and hyphens can occur.
        writer.write(StringSpan(unsafe_from_utf8=Span(output)))
