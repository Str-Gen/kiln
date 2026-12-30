"""Lexical Windows paths on every host. See docs/windows-path.md."""

from std.collections import ImmSpan
from std.iter import IterableOwned, Iterator, StopIteration
from ._lane_search import _Hits, _find_lane
from .stable_partition import LanePredicate
from ._path_leaf import _extension_start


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


@fieldwise_init
struct _Separator(LanePredicate):
    comptime dtype = DType.uint8

    def matches[width: Int](self, x: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        return x.eq(47) | x.eq(92)


@fieldwise_init
struct _WindowsParts[width: Int, o: ImmOrigin](
    IterableOwned, Iterator, Movable
):
    comptime Element = StringSpan[Self.o]
    comptime IteratorOwnedType = Self
    var _text: Self.Element
    var _root: _Root
    var _at: Int
    var _hits: _Hits[Self.width]

    def __iter__(var self) -> Self:
        return self^

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        if self._at == -3:
            return 0, {0}
        return 0, None

    @inline(.always)
    def __next__(mut self) raises StopIteration -> Self.Element:
        var b = self._text.as_bytes()
        if self._at < 0:
            if self._at == -3:
                raise StopIteration()
            var name = self._root.name
            if self._at == -2:
                self._at = -1
                if name:
                    return self._text[byte=:name]
            self._at = self._root.after
            if self._at == len(b):
                self._at = -3
            if self._root.after != name:
                return self._text[byte = name : name + 1]
            if self._at < 0:
                raise StopIteration()
        var start = self._at
        var end = self._hits.next(b, start, _Separator())
        if end == len(b):
            self._at = -3
        else:
            self._at = end + 1
            while self._at < len(b) and _separator(b[self._at]):
                self._at += 1
            # At the end, yield an empty name on the next call.
        return self._text[byte=start:end]


def _append_separator(mut data: String):
    var b = data.as_bytes()
    if len(b) and not _separator(b[len(b) - 1]) and b[len(b) - 1] != 58:
        data += "\\"


def _ends_in_parent(b: ImmSpan[UInt8, _]) -> Bool:
    var n = len(b)
    return (
        n >= 2
        and b[n - 1] == 46
        and b[n - 2] == 46
        and (n == 2 or _separator(b[n - 3]) or b[n - 3] == 58)
    )


def _cancel(mut data: String, protected: Int) -> Bool:
    # Each scanned name is removed, unless it is just two dots.
    var b = data.as_bytes()
    var end = len(b)
    if end > protected and _separator(b[end - 1]):
        end -= 1
    var i = end
    while i > protected and not _separator(b[i - 1]):
        i -= 1
    if i == end or (end - i == 2 and b[i] == 46 and b[i + 1] == 46):
        return False
    data.resize(i)
    return True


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

    def _filename_start[width: Int](self) -> Int:
        comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid path width"
        var tail = self.relative_path().as_bytes()
        var i = _find_lane[width, True, True](tail, _Separator())
        return self._root.after + (0 if i == len(tail) else i + 1)

    def filename[
        width: Int = 1
    ](self) -> StringSpan[String._InteriorOrigin[origin_of(self._text)]]:
        """Borrow the last name until move or drop, using parts widths.

        Empty, root and trailing separator yield the empty suffix.
        O(1 + filename bytes + width) work and O(width) scratch.
        """
        return StringSpan(self._text)[byte = self._filename_start[width]() :]

    def stem[
        width: Int = 1
    ](self) -> StringSpan[String._InteriorOrigin[origin_of(self._text)]]:
        """Borrow the name before its last extension. Same bounds as filename.

        Empty for a missing filename. Keep dot and dot-dot intact.
        """
        var name = self.filename[width]()
        var end = _extension_start[width](name.as_bytes())
        return name[byte=0:end]

    def extension[
        width: Int = 1
    ](self) -> StringSpan[String._InteriorOrigin[origin_of(self._text)]]:
        """Borrow the last extension with its dot, or the empty suffix.

        Ignore an initial dot and dot-dot. Lifetime, widths and costs as filename.
        """
        var name = self.filename[width]()
        var start = _extension_start[width](name.as_bytes())
        return name[byte=start:]

    def parent_path[
        width: Int = 1
    ](self) -> StringSpan[String._InteriorOrigin[origin_of(self._text)]]:
        """Borrow the original prefix until move or drop, using parts widths.

        Preserve roots and empty paths. A trailing separator removes only
        the final separator run. O(1 + removed bytes + width) work and
        O(width) scratch.
        """
        var text = StringSpan(self._text)
        if self._root.after == text.byte_length():
            return text
        var start = self._filename_start[width]()
        var before = text.as_bytes()[self._root.after : start]
        var i = _find_lane[width, False, True](before, _Separator())
        if i == len(before):
            return self.root_path()
        return text[byte = 0 : self._root.after + i + 1]

    def parts[
        width: Int = 1
    ](
        self,
    ) -> _WindowsParts[
        width, String._InteriorOrigin[origin_of(self._text)]
    ]:
        """Iterate borrowed root and names in linear time with O(1) space.

        O(1) setup. Empty input yields nothing. A final separator
        after a name produces an empty last filename. Keep the owner
        unchanged while using the cursor or its results.
        """
        comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid path width"
        return {StringSpan(self._text), self._root, -2, _Hits[width]()}

    def __init__(out self, *, var _owned: String):
        # Internal path from checked components only. Concatenation
        # can turn an incomplete network name into a complete one.
        self._root = _root(_owned)
        self._text = _owned^

    def join(self, suffix: StringSpan) raises WindowsPathError -> Self:
        """Return a detached path in O(1+combined bytes) time and space.

        Reject NUL. Keep the left root name for a root-relative suffix.
        Replace on a different name or absolute suffix. An empty
        suffix adds a backslash only after a filename.
        """
        _check(suffix)
        var r = _root(suffix)
        var rooted = r.after > r.name
        if r.name and (rooted or suffix[byte = : r.name] != self.root_name()):
            return Self(_owned=String(suffix))
        if rooted:
            return Self(_owned=String(self.root_name(), suffix))

        var left = self._text.as_bytes()
        var insert = False
        if len(left) and not _separator(left[len(left) - 1]):
            if suffix:
                insert = left[len(left) - 1] != 58
            else:
                insert = len(left) > self._root.name
        var relative = suffix[byte = r.name :]
        if insert:
            return Self(_owned=String(self._text, "\\", relative))
        return Self(_owned=String(self._text, relative))

    def lexically_normal[width: Int = 1](self) -> Self:
        """Resolve dots and mixed separators into a detached path.

        Never step above a root directory. Empty input stays empty.
        Linear time and result capacity, O(1) auxiliary space. A
        cancelled name can leave its preceding separator in place.
        """
        var data = String(capacity_bytes=self._text.byte_length())
        data += self.root_name()
        var rooted = self.has_root_directory()
        if rooted:
            data += "\\"
        var protected = data.byte_length()
        var skip = Int(self._root.name > 0) + Int(rooted)
        var trailing = False
        for name in self.parts[width]():
            if skip:
                skip -= 1
                continue
            trailing = not name or name == "."
            if trailing:
                continue
            if name == ".." and (_cancel(data, protected) or rooted):
                continue
            _append_separator(data)
            data += name
        if not data and self._text:
            data += "."
        elif trailing and not _ends_in_parent(data.as_bytes()):
            _append_separator(data)
        return Self(_owned=data^)
