"""Owned URI field and segment edits. See docs/url-editing.md."""
from std.collections import ImmSpan
from std.sys import size_of
from std.bit import count_trailing_zeros
from ._lane_mask import _lane_mask
from .url import (
    PathSegments,
    QueryPairs,
    URLError,
    percent_decode,
    percent_encode,
)


def _check_width[width: Int]():
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid URI scan width"


def _checked_size(n: Int, extra: Int) raises URLError -> Int:
    if extra > Int.max - n:
        raise URLError.length_overflow()
    return n + extra


def _room(n: Int) raises URLError:
    if n > Int.max // size_of[String]():
        raise URLError.length_overflow()


def _check(i: Int, n: Int) raises URLError:
    if i < 0 or i >= n:
        raise URLError.invalid_index(i)


def _ascii(data: ImmSpan[UInt8, _]) -> String:
    # SAFETY: callers supply either validated ASCII or percent_encode output.
    return String(unsafe_from_utf8=data)


def _own_parts[
    width: Int, delimiter: Int
](data: ImmSpan[UInt8, _], var start: Int, count: Int) raises URLError -> List[
    String
]:
    # The validated count includes empty fields at either end. Every
    # delimiter marks a boundary between complete ASCII fields.
    _room(count)
    var parts = List[String](capacity=count)
    if not count:
        return parts^
    var i = start
    comptime if width > 1:
        while i <= len(data) - width:
            # SAFETY: this load is entirely within a validated field list.
            var group = data.unsafe_ptr().unsafe_load[width=width](i)
            var separators = _lane_mask(group.eq(UInt8(delimiter)))
            while separators:
                var at = i + Int(count_trailing_zeros(separators))
                parts.append(_ascii(data[start:at]))
                start = at + 1
                separators &= separators - 1
            i += width
    while i < len(data):
        if data[i] == UInt8(delimiter):
            parts.append(_ascii(data[start:i]))
            start = i + 1
        i += 1
    parts.append(_ascii(data[start:]))
    return parts^


def _field(key: ImmSpan[UInt8, _]) raises URLError -> String:
    var raw = percent_encode(
        key,
        allowed="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~!$'()*+,;:@/?",
    )
    return _ascii(raw)


def _pair(
    key: ImmSpan[UInt8, _], value: ImmSpan[UInt8, _]
) raises URLError -> String:
    var result = _field(key)
    var raw = percent_encode(
        value,
        allowed="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~!$'()*+,;=:@/?",
    )
    _ = _checked_size(_checked_size(result.byte_length(), 1), len(raw))
    result.write("=", _ascii(raw))
    return result^


def _encoded_field(data: ImmSpan[UInt8, _]) raises URLError -> String:
    _ = QueryPairs(data)
    for i in range(len(data)):
        if data[i] == 38:
            raise URLError.invalid_character(i)
    return _ascii(data)


def _text_length(parts: List[String]) raises URLError -> Int:
    var size = max(0, len(parts) - 1)
    for s in parts:
        size = _checked_size(size, s.byte_length())
    return size


struct QueryEditor[width: Int = 1](Copyable, Movable, Sized):
    """Own encoded query fields in order. Preserve duplicates and flags.

    Load encoded input at widths 1 (default), 2, 4, 8, 16, 32 or 64.
    Edits use zero-based indices. Erasing shifts later indices down.
    No views escape. Copies own independent bytes. A sole empty flag
    has no distinct rendering and raises ambiguous_query before editing.
    """

    var _parts: List[String]

    def __init__(out self):
        """Create an empty query in O(1)."""
        _check_width[Self.width]()
        self._parts = List[String]()

    def __init__(out self, data: ImmSpan[UInt8, _]) raises URLError:
        """Validate and own a query without its '?' in O(1+n) time and space."""
        _check_width[Self.width]()
        var fields = QueryPairs[data.origin, Self.width](data)
        self._parts = _own_parts[Self.width, 38](data, 0, len(fields))

    def __len__(self) -> Int:
        """Return the number of fields in O(1)."""
        return len(self._parts)

    def key(self, i: Int) raises URLError -> List[UInt8]:
        """Check the index and own decoded key bytes in O(1+field bytes)."""
        _check(i, len(self))
        ref part = self._parts[i]
        var cut = part.find("=").or_else(part.byte_length())
        return percent_decode(part.as_bytes()[:cut])

    def value(self, i: Int) raises URLError -> Optional[List[UInt8]]:
        """Return None for a flag. Decode one field in O(1+field bytes)."""
        _check(i, len(self))
        ref part = self._parts[i]
        var cut = part.find("=")
        if not cut:
            return None
        return percent_decode(part.as_bytes()[cut.value() + 1 :])

    def _append(mut self, var part: String) raises URLError:
        if not part and not self._parts:
            raise URLError.ambiguous_query()
        _room(len(self) + 1)
        self._parts.append(part^)

    def _replace(mut self, i: Int, var part: String) raises URLError:
        if not part and len(self) == 1:
            raise URLError.ambiguous_query()
        self._parts[i] = part^

    def append(mut self, key: ImmSpan[UInt8, _]) raises URLError:
        """Add a decoded flag in amortized O(1+key bytes)."""
        self._append(_field(key))

    def append(
        mut self, key: ImmSpan[UInt8, _], value: ImmSpan[UInt8, _]
    ) raises URLError:
        """Add decoded key and value in amortized O(1+input bytes)."""
        self._append(_pair(key, value))

    def append_encoded(mut self, field: ImmSpan[UInt8, _]) raises URLError:
        """Validate one encoded field, then append in amortized O(1+bytes)."""
        self._append(_encoded_field(field))

    def replace(mut self, i: Int, key: ImmSpan[UInt8, _]) raises URLError:
        """Check i and replace by a decoded flag in O(1+key bytes)."""
        _check(i, len(self))
        self._replace(i, _field(key))

    def replace(
        mut self, i: Int, key: ImmSpan[UInt8, _], value: ImmSpan[UInt8, _]
    ) raises URLError:
        """Check i and replace by a decoded pair in O(1+input bytes)."""
        _check(i, len(self))
        self._replace(i, _pair(key, value))

    def replace_encoded(
        mut self, i: Int, field: ImmSpan[UInt8, _]
    ) raises URLError:
        """Check i, validate one field and replace in O(1+field bytes)."""
        _check(i, len(self))
        self._replace(i, _encoded_field(field))

    def erase(mut self, i: Int) raises URLError:
        """Erase a valid field in O(1+following fields)."""
        _check(i, len(self))
        if len(self) == 2 and not self._parts[1 - i]:
            raise URLError.ambiguous_query()
        _ = self._parts.pop(i)

    def encoded(self) raises URLError -> String:
        """Join without a leading '?' in O(1+output bytes) time and space."""
        var text = String(capacity_bytes=_text_length(self._parts))
        for i in range(len(self)):
            if i:
                text.write("&")
            text.write(self._parts[i])
        return text^


def _segment(data: ImmSpan[UInt8, _]) raises URLError -> String:
    var raw = percent_encode(
        data,
        allowed="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~!$&'()*+,;=:@",
    )
    return _ascii(raw)


def _encoded_segment(data: ImmSpan[UInt8, _]) raises URLError -> String:
    _ = PathSegments(data)
    for i in range(len(data)):
        if data[i] == 47:
            raise URLError.invalid_character(i)
    return _ascii(data)


struct PathEditor[width: Int = 1](Copyable, Movable, Sized):
    """Own the encoded components of an absolute or relative URI path.

    Load encoded input at widths 1 (default), 2, 4, 8, 16, 32 or 64.
    A leading './' or '/./' protects an initial empty segment or a
    literal dot before other segments. Omit the protective dot on read.
    Escape relative first-segment colons on write. Erase shifts indices.
    All results own their bytes. Copies are independent.
    """

    var _absolute: Bool
    var _parts: List[String]

    def __init__(out self):
        """Create an empty relative path in O(1)."""
        _check_width[Self.width]()
        self._absolute = False
        self._parts = List[String]()

    def __init__(out self, data: ImmSpan[UInt8, _]) raises URLError:
        """Validate and own a path in O(1+n) time and space."""
        _check_width[Self.width]()
        var segments = PathSegments[data.origin, Self.width](data)
        self._absolute = segments.is_absolute()
        var start = Int(self._absolute)
        var count = len(segments)
        if count > 1 and data[start] == 46 and data[start + 1] == 47:
            count -= 1
            start += 2
        comptime if Self.width == 1:
            _room(count)
            self._parts = List[String](capacity=count)
            for part in segments:
                if part.start >= start:
                    self._parts.append(_ascii(part.encoded))
        else:
            self._parts = _own_parts[Self.width, 47](data, start, count)

    def __len__(self) -> Int:
        """Count data segments in O(1), excluding the leading slash."""
        return len(self._parts)

    def is_absolute(self) -> Bool:
        """Check for a root slash in O(1)."""
        return self._absolute

    def segment(self, i: Int) raises URLError -> List[UInt8]:
        """Check i and own the decoded bytes in O(1+segment bytes)."""
        _check(i, len(self))
        return percent_decode(self._parts[i].as_bytes())

    def append(mut self, data: ImmSpan[UInt8, _]) raises URLError:
        """Append one decoded segment in amortized O(1+input bytes)."""
        _room(len(self) + 1)
        self._parts.append(_segment(data))

    def append_encoded(mut self, data: ImmSpan[UInt8, _]) raises URLError:
        """Check one encoded segment and append in amortized O(1+bytes)."""
        _room(len(self) + 1)
        self._parts.append(_encoded_segment(data))

    def replace(mut self, i: Int, data: ImmSpan[UInt8, _]) raises URLError:
        """Check i and replace with decoded data in O(1+input bytes)."""
        _check(i, len(self))
        self._parts[i] = _segment(data)

    def replace_encoded(
        mut self, i: Int, data: ImmSpan[UInt8, _]
    ) raises URLError:
        """Check i, validate one segment and replace in O(1+input bytes)."""
        _check(i, len(self))
        self._parts[i] = _encoded_segment(data)

    def erase(mut self, i: Int) raises URLError:
        """Erase a checked segment in O(1+following segments)."""
        _check(i, len(self))
        _ = self._parts.pop(i)

    def encoded(self) raises URLError -> String:
        """Render a standalone path in O(1+output bytes) time and space."""
        var size = _checked_size(_text_length(self._parts), Int(self._absolute))
        var protect = len(self) > 0 and (
            not self._parts[0] or (self._parts[0] == "." and len(self) > 1)
        )
        if protect:
            size = _checked_size(size, 2)
        elif not self._absolute and len(self):
            for c in self._parts[0].as_bytes():
                if c == 58:
                    size = _checked_size(size, 2)
        var output = String(capacity_bytes=size)
        if self._absolute:
            output.write("/")
        if protect:
            output.write("./")
        if self._parts:
            ref segment = self._parts[0]
            if not self._absolute and segment.find(":"):
                var start = 0
                var raw = segment.as_bytes()
                for j in range(len(raw)):
                    if raw[j] == 58:
                        output.write(segment[byte=start:j], "%3A")
                        start = j + 1
                output.write(segment[byte=start:])
            else:
                output.write(segment)
        for i in range(1, len(self)):
            output.write("/")
            output.write(self._parts[i])
        return output^
