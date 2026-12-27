"""Borrowed views of URI components. See docs/url.md."""

from std.collections import ImmSpan
from .url import (
    URLError,
    _alpha,
    _digit,
    _escape,
    _scan_url,
    _sub_delim,
    _unreserved,
)


@fieldwise_init
struct URIComponent[origin: ImmOrigin](ImplicitlyCopyable):
    """Encoded bytes and half-open offsets in the original URI.

    Absent components have start=end=−1 and an empty span. Views and
    copies borrow the original bytes. O(1) value construction and copying.
    """

    var encoded: ImmSpan[UInt8, Self.origin]
    var start: Int
    var end: Int

    def present(self) -> Bool:
        """Distinguish present (including empty) from absent in O(1)."""
        return self.start >= 0


def _part[
    origin: ImmOrigin
](data: ImmSpan[UInt8, origin], start: Int = -1, end: Int = -1) -> URIComponent[
    origin
]:
    if start < 0:
        return URIComponent(data[:0], -1, -1)
    return URIComponent(data[start:end], start, end)


def _hex(c: UInt8) -> Bool:
    var letter = c | 32
    return _digit(c) or (letter >= 97 and letter <= 102)


def _ipv4_tail(data: ImmSpan[UInt8, _]) -> Bool:
    var i = 0
    for part in range(4):
        if part:
            if i == len(data) or data[i] != 46:
                return False
            i += 1
        var start = i
        var value = 0
        while i < len(data) and _digit(data[i]):
            if i - start == 3:
                return False
            value = value * 10 + Int(data[i]) - 48
            i += 1
        if start == i or (i - start > 1 and data[start] == 48) or value > 255:
            return False
    return i == len(data)


def _ipv6(data: ImmSpan[UInt8, _]) -> Bool:
    # Each h16 contributes one word, a final dotted quad contributes two.
    # A single double colon must stand for at least one omitted word.
    var n = len(data)
    var compressed = n >= 2 and data[0] == 58 and data[1] == 58
    var i = 2 if compressed else 0
    var words = 0
    while i < n:
        var start = i
        var dotted = False
        while i < n and data[i] != 58:
            if data[i] == 46:
                dotted = True
            elif not _hex(data[i]):
                return False
            i += 1
        if dotted:
            if i != n or not _ipv4_tail(data[start:]):
                return False
            words += 2
        else:
            if i == start or i - start > 4:
                return False
            words += 1
        if words > 8:
            return False
        if i == n:
            break
        i += 1
        if i == n:
            return False
        if data[i] == 58:
            if compressed:
                return False
            compressed = True
            i += 1
    return words < 8 if compressed else words == 8


def _literal(data: ImmSpan[UInt8, _]) -> Bool:
    if not data or (data[0] | 32) != 118:
        return _ipv6(data)
    # IPvFuture: v, a nonempty hex version, a dot and a nonempty address.
    var i = 1
    while i < len(data) and _hex(data[i]):
        i += 1
    if i == 1 or i == len(data) or data[i] != 46 or i + 1 == len(data):
        return False
    for c in data[i + 1 :]:
        if not (_unreserved(c) or _sub_delim(c) or c == 58):
            return False
    return True


enum _Chars(Equatable, ImplicitlyCopyable):
    case userinfo
    case host


def _validate(
    data: ImmSpan[UInt8, _], start: Int, end: Int, chars: _Chars
) raises URLError:
    var i = start
    while i < end:
        var c = data[i]
        if c == 37:
            # Limit the escape to this field, preserving absolute offsets.
            _ = _escape(data[:end], i)
            i += 3
            continue
        if not (
            _unreserved(c)
            or _sub_delim(c)
            or (chars == _Chars.userinfo and c == 58)
        ):
            raise URLError.invalid_character(i)
        i += 1


def _authority[
    origin: ImmOrigin
](data: ImmSpan[UInt8, origin], start: Int, end: Int) raises URLError -> Tuple[
    URIComponent[origin], URIComponent[origin], URIComponent[origin]
]:
    var userinfo = _part(data)
    var port = _part(data)
    var host_start = start
    for i in range(start, end):
        if data[i] == 64:
            _validate(data, start, i, _Chars.userinfo)
            userinfo = _part(data, start, i)
            host_start = i + 1
            break
    var host_end = host_start
    if host_start < end and data[host_start] == 91:
        host_end += 1
        while host_end < end and data[host_end] != 93:
            host_end += 1
        if host_end == end or not _literal(data[host_start + 1 : host_end]):
            raise URLError.invalid_literal(host_start)
        host_end += 1
    else:
        while host_end < end and data[host_end] != 58:
            host_end += 1
        _validate(data, host_start, host_end, _Chars.host)
    if host_end < end:
        if data[host_end] != 58:
            raise URLError.invalid_character(host_end)
        for i in range(host_end + 1, end):
            if not _digit(data[i]):
                raise URLError.invalid_port(i)
        port = _part(data, host_end + 1, end)
    return userinfo, _part(data, host_start, host_end), port


struct URIView[origin: ImmOrigin, width: Int = 1](ImplicitlyCopyable):
    """One URI or optional relative reference, borrowing original bytes.

    Path, query and fragment scans accept widths 1 (default), 2, 4,
    8, 16, 32 and 64. Preserve spelling, escapes and empty fields. Exclude delimiters except
    brackets in a literal host. Authority also spans its internal delimiters.
    Host is present exactly when authority is present. Path is always
    present. No decoding, scheme policy, network operations or normalization.
    Keep the input alive and unchanged through the last use of any view.
    Construction takes O(n+1) time with constant scratch, copies take O(1).
    """

    var scheme: URIComponent[Self.origin]
    var authority: URIComponent[Self.origin]
    var userinfo: URIComponent[Self.origin]
    var host: URIComponent[Self.origin]
    var port: URIComponent[Self.origin]
    var path: URIComponent[Self.origin]
    var query: URIComponent[Self.origin]
    var fragment: URIComponent[Self.origin]

    def __init__(
        out self,
        data: ImmSpan[UInt8, Self.origin],
        *,
        allow_relative: Bool = False,
    ) raises URLError:
        """Check URI syntax before exposing any ranges.

        Require a scheme unless allow_relative is set. Relative references
        may be empty. A colon in a relative first segment must be escaped.

        Require ASCII scheme and URI bytes. Accept rootless and empty paths,
        bracketed IPv6 and IPvFuture without zone IDs, registered names and
        digit-only ports of any length including empty. Reject raw brackets
        in path, query and fragment. Report literal failures at the opening
        bracket. Other errors identify absolute input offsets.
        """
        var n = len(data)
        var i = 0
        var scheme = _part(data)
        var required = not allow_relative
        if allow_relative:
            # A colon before the first slash, query or fragment marker
            # can only terminate a valid scheme.
            for c in data:
                if c == 58:
                    required = True
                    break
                if c == 47 or c == 63 or c == 35:
                    break
        if required:
            if not n or not _alpha(data[0]):
                raise URLError.invalid_scheme(0)
            i = 1
            while i < n and data[i] != 58:
                var c = data[i]
                if not (
                    _alpha(c) or _digit(c) or c == 43 or c == 45 or c == 46
                ):
                    raise URLError.invalid_scheme(i)
                i += 1
            if i == n:
                raise URLError.invalid_scheme(i)
            scheme = _part(data, 0, i)
            i += 1
        var authority = _part(data)
        var userinfo = _part(data)
        var host = _part(data)
        var port = _part(data)
        if n - i >= 2 and data[i] == 47 and data[i + 1] == 47:
            i += 2
            var start = i
            while i < n and data[i] != 47 and data[i] != 63 and data[i] != 35:
                i += 1
            authority = _part(data, start, i)
            userinfo, host, port = _authority(data, start, i)

        var path_start = i
        while i < n and data[i] != 63 and data[i] != 35:
            i += 1
        _ = _scan_url[Self.width, False, 0](data, path_start, i)
        var path = _part(data, path_start, i)
        var query = _part(data)
        var fragment = _part(data)
        if i < n and data[i] == 63:
            i += 1
            var start = i
            while i < n and data[i] != 35:
                i += 1
            _ = _scan_url[Self.width, True, 0](data, start, i)
            query = _part(data, start, i)
        if i < n:
            _ = _scan_url[Self.width, True, 0](data, i + 1, n)
            fragment = _part(data, i + 1, n)

        self.scheme = scheme
        self.authority = authority
        self.userinfo = userinfo
        self.host = host
        self.port = port
        self.path = path
        self.query = query
        self.fragment = fragment
