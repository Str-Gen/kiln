"""Purely lexical paths with POSIX separators and borrowed components."""
from std.collections import ImmSpan


enum PosixPathError(Equatable, ImplicitlyCopyable, Writable):
    """Paths and path edits must be free of embedded NUL bytes."""

    case embedded_nul


def _check_path(text: StringSpan) raises PosixPathError:
    for c in text.as_bytes():
        if c == 0:
            raise PosixPathError.embedded_nul


def _leaf(bytes: ImmSpan[UInt8, _]) -> Int:
    var i = len(bytes)
    while i > 0 and bytes[i - 1] != 47:
        i -= 1
    return i


def _extension(bytes: ImmSpan[UInt8, _]) -> Int:
    # Dot one and two are complete names. A first dot never starts
    # an extension, but later dots in a hidden filename can do so.
    var start = _leaf(bytes)
    if (
        len(bytes) == start + 2
        and bytes[start] == 46
        and bytes[start + 1] == 46
    ):
        return len(bytes)
    for i in range(len(bytes) - 1, start, -1):
        if bytes[i] == 46:
            return i
    return len(bytes)


def _append(mut data: String, piece: StringSpan):
    var n = len(data.as_bytes())
    if n and data.as_bytes()[n - 1] != 47:
        data += "/"
    data += piece


struct PosixPath(Copyable, Equatable, Movable, Writable):
    """Own a NUL-free UTF-8 path. Never inspect a filesystem.

    A leading slash run identifies one absolute root, including
    exactly two slashes. Backslashes are ordinary characters.
    Preserve the original spelling, including trailing separators.
    Queries and edits are linear in the input and result sizes or
    better. Borrowed views expire on replacement, move or drop.
    """

    var _text: String

    def __init__(out self, text: StringSpan) raises PosixPathError:
        """Check for embedded NUL and copy text, including an empty path."""
        _check_path(text)
        self._text = String(text)

    def __init__(out self, *, var _owned: String):
        # Internal construction from checked components only.
        self._text = _owned^

    def write_to(self, mut writer: Some[Writer]):
        """Write the original spelling."""
        writer.write(self._text)

    def __eq__(self, other: Self) -> Bool:
        """Compare spellings exactly, without normalization."""
        return self._text == other._text

    def is_absolute(self) -> Bool:
        """Return whether the spelling starts with a slash in O(1)."""
        var bytes = self._text.as_bytes()
        return Bool(bytes) and bytes[0] == 47

    def filename(
        self,
    ) -> StringSpan[String._InteriorOrigin[origin_of(self._text)]]:
        """Borrow the final filename. A trailing slash gives an empty name."""
        var text = StringSpan(self._text)
        return text[byte = _leaf(text.as_bytes()) :]

    def stem(self) -> StringSpan[String._InteriorOrigin[origin_of(self._text)]]:
        """Borrow the final filename without its last extension."""
        var text = StringSpan(self._text)
        var bytes = text.as_bytes()
        return text[byte = _leaf(bytes) : _extension(bytes)]

    def extension(
        self,
    ) -> StringSpan[String._InteriorOrigin[origin_of(self._text)]]:
        """Borrow the suffix including its dot. Ignore the first dot."""
        var text = StringSpan(self._text)
        return text[byte = _extension(text.as_bytes()) :]

    def parent_path(self) -> Self:
        """Remove the last element and its separators. Preserve a bare root."""
        var text = StringSpan(self._text)
        var bytes = text.as_bytes()
        var i = _leaf(bytes)
        var end = i
        while end > 0 and bytes[end - 1] == 47:
            end -= 1
        if end == 0 and i > 0:
            if i == len(bytes):
                return self.copy()
            end = 1
        return Self(_owned=String(text[byte=0:end]))

    def parts(
        self,
    ) -> List[StringSpan[String._InteriorOrigin[origin_of(self._text)]]]:
        """Borrow the root, nonempty filenames and a trailing empty element.

        Return one slash for an absolute root and one empty element
        after a final separator following a filename. O(k) storage
        for k elements.
        """
        var text = StringSpan(self._text)
        var bytes = text.as_bytes()
        var pieces = List[
            StringSpan[String._InteriorOrigin[origin_of(self._text)]]
        ]()
        if self.is_absolute():
            pieces.append(text[byte=0:1])
        var i = 0
        while i < len(bytes):
            while i < len(bytes) and bytes[i] == 47:
                i += 1
            if i == len(bytes):
                if len(pieces) > Int(self.is_absolute()):
                    pieces.append(text[byte=i:i])
                break
            var start = i
            while i < len(bytes) and bytes[i] != 47:
                i += 1
            pieces.append(text[byte=start:i])
        return pieces^

    def join(self, suffix: StringSpan) raises PosixPathError -> Self:
        """Append a path, replacing the whole prefix for an absolute suffix.

        An empty suffix appends a separator after a nonempty filename.
        """
        _check_path(suffix)
        if suffix and suffix.as_bytes()[0] == 47:
            return Self(_owned=String(suffix))
        var joined = self._text.copy()
        _append(joined, suffix)
        return Self(_owned=joined^)

    def replace_filename(self, name: StringSpan) raises PosixPathError -> Self:
        """Remove the final filename and join the checked replacement path."""
        _check_path(name)
        if name and name.as_bytes()[0] == 47:
            return Self(_owned=String(name))
        var text = StringSpan(self._text)
        var data = String(text[byte = 0 : _leaf(text.as_bytes())])
        data += name
        return Self(_owned=data^)

    def replace_extension(
        self, suffix: StringSpan = ""
    ) raises PosixPathError -> Self:
        """Replace the last extension, adding a dot if needed. Empty removes."""
        _check_path(suffix)
        var text = StringSpan(self._text)
        var data = String(text[byte = 0 : _extension(text.as_bytes())])
        if suffix and suffix.as_bytes()[0] != 46:
            data += "."
        data += suffix
        return Self(_owned=data^)

    def lexically_normal(self) -> Self:
        """Remove redundant separators, dots and cancellable parent steps.

        Keep uncancelled parents on relative paths only. Keep trailing
        directory separators after ordinary names. Empty input stays
        empty. Use O(k) temporary entries for k components.
        """
        if not self._text:
            return self.copy()
        var pieces = self.parts()
        var absolute = self.is_absolute()
        var stack = List[Int](capacity=len(pieces))
        var trailing = False
        for i in range(Int(absolute), len(pieces)):
            ref part = pieces[i]
            trailing = True
            if not part or part == ".":
                continue
            if part == "..":
                if stack and pieces[stack[len(stack) - 1]] != "..":
                    _ = stack.pop()
                    continue
                if absolute:
                    continue
            stack.append(i)
            trailing = False
        var data = String()
        if absolute:
            data += "/"
        for i in stack:
            _append(data, pieces[i])
        if not data:
            data += "."
        elif trailing and stack and pieces[stack[len(stack) - 1]] != "..":
            data += "/"
        return Self(_owned=data^)

    def lexically_relative(self, base: Self) -> Optional[Self]:
        """Find a lexical route from base, without prior normalization.

        Return no path for incompatible roots or negative unmatched
        base depth. Equal components yield dot. O(k) temporary storage
        for k total components.
        """
        if self.is_absolute() != base.is_absolute():
            return None
        var target = self.parts()
        var start = base.parts()
        var i = 0
        while i < min(len(target), len(start)) and target[i] == start[i]:
            i += 1
        var depth = 0
        for j in range(i, len(start)):
            if start[j] == "..":
                depth -= 1
            elif start[j] and start[j] != ".":
                depth += 1
        if depth < 0:
            return None
        if depth == 0 and (i == len(target) or not target[i]):
            return Self(_owned=".")
        var data = String()
        for _ in range(depth):
            _append(data, "..")
        for j in range(i, len(target)):
            _append(data, target[j])
        return Self(_owned=data^)

    def lexically_proximate(self, base: Self) -> Self:
        """Return the relative route, or a copy of this path on failure."""
        var path = self.lexically_relative(base)
        if path:
            return path.take()
        return self.copy()
