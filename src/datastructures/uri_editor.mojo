"""Owned URI component editing. See docs/uri-editor.md."""
from std.collections import ImmSpan
from .uri import URIView, _scheme_char, _authority
from .url import URLError, _alpha, _scan_url, percent_encode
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

    def set_encoded_authority(
        mut self, value: ImmSpan[UInt8, _]
    ) raises URLError:
        """Set a validated authority, excluding //, even when empty.

        O(k+1) time and space for k bytes plus O(p+1) if the p-byte
        path needs a slash. Reject errors before changing either part.
        """
        _ = _authority(value, 0, len(value))
        var prefix = not self._path.startswith("/") and Bool(self._path)
        var fixed = len(self) - self._authority.byte_length()
        _ = _size(fixed, _checked_size(len(value), 3 if prefix else 2))
        var next = String("//") + _ascii(value)
        if prefix:
            var adjusted = String("/") + self._path
            self._path = adjusted^
        self._authority = next^

    def remove_authority(mut self):
        """Remove a present authority without changing a path into one.

        O(1), plus O(p+1) time and space to protect a leading double
        slash on a path of length p. Absent authority is a no-op.
        """
        if self._authority:
            if self._path.startswith("//"):
                var adjusted = String("/.") + self._path
                self._path = adjusted^
            self._authority = String()

    def _install_path(mut self, data: ImmSpan[UInt8, _]) raises URLError:
        var base = len(self) - self._path.byte_length()
        var size = _size(base, len(data))
        if self._authority and data and data[0] != 47:
            _ = _size(size, 1)
            self._path = String("/") + _ascii(data)
        elif (
            not self._authority
            and len(data) >= 2
            and data[0] == 47
            and data[1] == 47
        ):
            _ = _size(size, 2)
            self._path = String("/.") + _ascii(data)
        elif not self._scheme and not self._authority:
            self._path = _relative(_ascii(data), base)
        else:
            self._path = _ascii(data)

    def set_encoded_path(mut self, data: ImmSpan[UInt8, _]) raises URLError:
        """Set a valid encoded path. Empty clears it. Keep escapes as written.

        Add a slash, dot prefix or first-segment colon escapes only when
        needed to protect the other components. O(k+1) time and space.
        """
        _ = _scan_url[Self.width, False, 0](data, 0, len(data))
        self._install_path(data)

    def set_path(mut self, data: ImmSpan[UInt8, _]) raises URLError:
        """Set a raw path, preserving slash separators and escaping other bytes.

        Empty clears the path. Apply the same structural adjustments as
        set_encoded_path. O(k+1) time and space for k input bytes.
        """
        var encoded = percent_encode(
            data,
            allowed="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~!$&'()*+,;=:@/",
        )
        self._install_path(encoded)

    def _install_query(mut self, data: ImmSpan[UInt8, _]) raises URLError:
        _ = _size(
            len(self) - self._query.byte_length(), _checked_size(len(data), 1)
        )
        self._query = String("?") + _ascii(data)

    def set_encoded_query(mut self, data: ImmSpan[UInt8, _]) raises URLError:
        """Store validated encoded bytes after a query delimiter.

        Empty leaves the delimiter present. Keep escape spelling and the
        existing fragment. O(k+1) time and space for k input bytes.
        """
        _ = _scan_url[Self.width, True, 0](data, 0, len(data))
        self._install_query(data)

    def set_query(mut self, data: ImmSpan[UInt8, _]) raises URLError:
        """Set a query from arbitrary bytes. Empty leaves a present query.

        Retain query punctuation such as &, =, +, slash and question mark.
        Escape percent and hash. O(k+1) time and space for k input bytes.
        """
        var encoded = percent_encode(
            data,
            allowed="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~!$&'()*+,;=:@/?",
        )
        self._install_query(encoded)

    def remove_query(mut self):
        """Drop a query and its delimiter in O(1). No effect if absent."""
        self._query = String()
