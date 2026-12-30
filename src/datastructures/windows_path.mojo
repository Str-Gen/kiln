"""Lexical Windows paths on every host. See docs/windows-path.md."""

from std.collections import ImmSpan


enum WindowsPathError(Equatable, ImplicitlyCopyable, Writable):
    """The original text or a supplied suffix contains a NUL byte."""

    case embedded_nul


def _separator(c: UInt8) -> Bool:
    return c == 47 or c == 92


def _letter(c: UInt8) -> Bool:
    return 97 <= (c | 32) <= 122


def _part_end(b: ImmSpan[UInt8, _], var i: Int) -> Int:
    while i < len(b) and not _separator(b[i]):
        i += 1
    return i


def _starts(b: ImmSpan[UInt8, _], i: Int, word: StringSpan) -> Bool:
    var chars = word.as_bytes()
    if len(b) - i < len(chars):
        return False
    for j in range(len(chars)):
        if (b[i + j] | 32) != chars[j]:
            return False
    return True


def _root_size(b: ImmSpan[UInt8, _]) -> Int:
    var n = len(b)
    var pos = 0
    if n and _separator(b[0]):
        if n > 1 and _separator(b[1]):
            if n == 2:
                return 2
            if _separator(b[2]):
                return 0
            if n >= 4 and (b[2] == 63 or b[2] == 46) and _separator(b[3]):
                pos = 4
            else:
                # The server and share belong to one indivisible root.
                var end = _part_end(b, 2)
                if end == n:
                    return n
                return _part_end(b, end + 1)
        else:
            var i = 7 if n >= 10 and _starts(b, 1, "global") else 1
            if (
                n - i < 3
                or b[i] != 63
                or b[i + 1] != 63
                or not _separator(b[i + 2])
            ):
                return 0
            pos = i + 3
        if n - pos >= 4 and _starts(b, pos, "unc") and _separator(b[pos + 3]):
            var server = _part_end(b, pos + 4)
            if server < n:
                return _part_end(b, server + 1)
    if n - pos >= 2 and _letter(b[pos]):
        var j = pos + 1
        while j < n:
            var c = b[j]
            if c == 58:
                return j + 1
            if not (_letter(c) or 48 <= c <= 57 or c == 36):
                break
            j += 1
    if pos:
        return _part_end(b, pos)
    return 0


@fieldwise_init
struct _Root(ImplicitlyCopyable):
    var name: Int
    var after: Int


def _root(text: StringSpan) -> _Root:
    var b = text.as_bytes()
    var name = _root_size(b)
    var after = name
    while after < len(b) and _separator(b[after]):
        after += 1
    return {name, after}


def _check(text: StringSpan) raises WindowsPathError:
    if text.find("\x00"):
        raise WindowsPathError.embedded_nul


struct WindowsPath(Copyable, Equatable, Movable, Writable):
    """Own exact UTF-8 spelling and cache two byte offsets into it.

    No filesystem access. End views before moving, replacing or
    dropping the owner. Deep copies take linear work and space.
    """

    var _text: String
    var _root: _Root

    def __init__(out self, text: StringSpan) raises WindowsPathError:
        """Reject embedded NUL. Copy even empty text in O(1+bytes) time and space.
        """
        _check(text)
        self._root = _root(text)
        self._text = String(text)

    def write_to(self, mut writer: Some[Writer]):
        """Write original bytes, possibly none, in one writer call."""
        writer.write(self._text)

    def __eq__(self, other: Self) -> Bool:
        """Compare exact spellings in O(1+bytes) time and O(1) space."""
        return self._text == other._text

    def has_root_directory(self) -> Bool:
        """Check for a separator immediately after the optional root name in O(1).
        """
        return self._root.after > self._root.name

    def is_absolute(self) -> Bool:
        """Require both a root name and directory in O(1). Empty paths are relative.
        """
        return self._root.name > 0 and self.has_root_directory()

    def root_name(
        self,
    ) -> StringSpan[String._InteriorOrigin[origin_of(self._text)]]:
        """Borrow the full root name, or an empty span, in O(1)."""
        return StringSpan(self._text)[byte = 0 : self._root.name]

    def root_directory(
        self,
    ) -> StringSpan[String._InteriorOrigin[origin_of(self._text)]]:
        """Borrow one original root separator, or an empty span, in O(1)."""
        var a = self._root.name
        return StringSpan(self._text)[
            byte = a : a + Int(self.has_root_directory())
        ]

    def root_path(
        self,
    ) -> StringSpan[String._InteriorOrigin[origin_of(self._text)]]:
        """Borrow name and one directory separator when present in O(1)."""
        var end = self._root.name + Int(self.has_root_directory())
        return StringSpan(self._text)[byte=0:end]

    def relative_path(
        self,
    ) -> StringSpan[String._InteriorOrigin[origin_of(self._text)]]:
        """Borrow the possibly empty suffix past all root separators in O(1)."""
        return StringSpan(self._text)[byte = self._root.after :]
