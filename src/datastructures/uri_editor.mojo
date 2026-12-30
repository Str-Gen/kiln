"""Owned URI component editing. See docs/uri-editor.md."""
from std.collections import ImmSpan
from .uri import URIView, _scheme_char
from .url import URLError, _alpha
from .url_edit import _checked_size, _check_width, _ascii


def _size(base: Int, extra: Int) raises URLError -> Int:
    # The pinned String constructor rounds capacity to a multiple of eight.
    var n = _checked_size(base, extra)
    if n > Int.max - 7:
        raise URLError.length_overflow()
    return n


def _relative(path: String, base: Int) raises URLError -> String:
    # A relative first segment cannot contain an unescaped colon.
    var data = path.as_bytes()
    var i = 0
    var extra = 0
    while i < len(data) and data[i] != 47:
        if data[i] == 58:
            extra = _checked_size(extra, 2)
        i += 1
    var n = _size(len(data), extra)
    _ = _size(base, n)
    if not extra:
        return path.copy()
    var result = String(capacity_bytes=n)
    var start = 0
    for j in range(i):
        if data[j] == 58:
            # SAFETY: all bytes have already passed ASCII URI validation.
            result.write(StringSpan(unsafe_from_utf8=data[start:j]), "%3A")
            start = j + 1
    result.write(StringSpan(unsafe_from_utf8=data[start:]))
    return result^


struct URIEditor[width: Int = 1](Copyable, Movable, Sized):
    """Independent URI parts, including their optional delimiters.

    Check encoded bytes using URIView at widths 1,2,4,8,16,32 or 64.
    Copies have value semantics, O(n+1) time and storage at worst.
    Changes preserve unrelated fields and keep the old state on error.
    """

    var _scheme: String
    var _authority: String
    var _path: String
    var _query: String
    var _fragment: String

    def __init__(out self):
        """Create an empty relative reference in O(1)."""
        _check_width[Self.width]()
        self._scheme = String()
        self._authority = String()
        self._path = String()
        self._query = String()
        self._fragment = String()

    def __init__(out self, data: ImmSpan[UInt8, _]) raises URLError:
        """Validate and own n bytes in O(n+1) time and space. Empty is valid."""
        _ = _size(0, len(data))
        var view = URIView[data.origin, Self.width](data, allow_relative=True)
        self = Self()
        if view.scheme.present():
            self._scheme = _ascii(data[: view.scheme.end + 1])
        if view.authority.present():
            self._authority = _ascii(
                data[view.authority.start - 2 : view.authority.end]
            )
        self._path = _ascii(view.path.encoded)
        if view.query.present():
            self._query = _ascii(data[view.query.start - 1 : view.query.end])
        if view.fragment.present():
            self._fragment = _ascii(data[view.fragment.start - 1 :])

    def __len__(self) -> Int:
        """Return the encoded byte count, including delimiters, in O(1)."""
        return (
            self._scheme.byte_length()
            + self._authority.byte_length()
            + self._path.byte_length()
            + self._query.byte_length()
            + self._fragment.byte_length()
        )

    def encoded(self) -> String:
        """Return independent ASCII output, even empty. O(n+1) time and space.
        """
        var out = String(capacity_bytes=len(self))
        out.write(
            self._scheme,
            self._authority,
            self._path,
            self._query,
            self._fragment,
        )
        return out^

    def set_scheme(mut self, name: ImmSpan[UInt8, _]) raises URLError:
        """Set a nonempty ASCII scheme without its colon. O(k+1) time and space.
        """
        if not name or not _alpha(name[0]):
            raise URLError.invalid_scheme(0)
        for i in range(1, len(name)):
            if not _scheme_char(name[i]):
                raise URLError.invalid_scheme(i)
        _ = _size(
            len(self) - self._scheme.byte_length(), _checked_size(len(name), 1)
        )
        self._scheme = _ascii(name) + ":"

    def remove_scheme(mut self) raises URLError:
        """Drop a present scheme. Escape first-segment colons if needed.

        Do nothing on absence. O(p+1) worst time and space for p path bytes.
        """
        if not self._scheme:
            return
        if not self._authority:
            self._path = _relative(
                self._path,
                self._query.byte_length() + self._fragment.byte_length(),
            )
        self._scheme = String()
