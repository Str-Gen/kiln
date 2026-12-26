"""Canonical URI spelling and shared path reduction."""
from std.bit import count_trailing_zeros
from std.collections import ImmSpan
from std.sys import size_of
from ._lane_mask import _lane_mask
from .uri import URIView
from .url import URLError, _escape, _unreserved
from .url_edit import _checked_size, _ascii


struct _URIOutput(Movable):
    var data: List[UInt8]

    def __init__(out self, capacity: Int):
        self.data = List[UInt8](capacity=capacity)

    def put(mut self, byte: UInt8) raises URLError:
        if len(self.data) == Int.max:
            raise URLError.length_overflow()
        self.data.append(byte)

    def add(mut self, bytes: ImmSpan[UInt8, _]) raises URLError:
        _ = _checked_size(len(self.data), len(bytes))
        self.data.extend(bytes)

    def finish(self) -> String:
        return _ascii(self.data)

    def component[
        width: Int, lower: Bool = False
    ](
        mut self, raw: ImmSpan[UInt8, _], *, escape_colon: Bool = False
    ) raises URLError:
        var digits = StringSpan("0123456789ABCDEF").as_bytes()
        var i = 0
        while i < len(raw):
            comptime if width > 1:
                var start = i
                while i <= len(raw) - width:
                    # SAFETY: the complete byte group lies in raw.
                    var c = raw.unsafe_ptr().unsafe_load[width=width](i)
                    var specials = c.eq(37)
                    comptime if lower:
                        specials |= c.ge(65) & c.le(90)
                    if escape_colon:
                        specials |= c.eq(58)
                    var bits = _lane_mask(specials)
                    if bits:
                        i += Int(count_trailing_zeros(bits))
                        break
                    i += width
                if i > start:
                    self.add(raw[start:i])
                    if i == len(raw):
                        break
            var b = raw[i]
            if b == 37:
                var code = _escape(raw, i)
                i += 3
                if _unreserved(code):
                    b = code
                else:
                    self.put(37)
                    self.put(digits[Int(code >> 4)])
                    self.put(digits[Int(code & 15)])
                    continue
            else:
                i += 1
            if escape_colon and b == 58:
                self.add("%3A".as_bytes())
            else:
                comptime if lower:
                    if 65 <= b <= 90:
                        b += 32
                self.put(b)


@fieldwise_init
struct _Piece(ImplicitlyCopyable):
    var start: Int
    var end: Int
    var parent: Bool


def _dots(text: ImmSpan[UInt8, _], strict: Bool) -> Int:
    # Count exactly one or two dots, recognizing %2e when requested.
    if len(text) > 6:
        return 0
    var i = 0
    var n = 0
    while i < len(text):
        if text[i] == 46:
            i += 1
        elif (
            not strict
            and len(text) - i >= 3
            and text[i] == 37
            and text[i + 1] == 50
            and (text[i + 2] | 32) == 101
        ):
            i += 3
        else:
            return 0
        n += 1
    return n if n <= 2 else 0


def _reduce_path[
    width: Int, canonical: Bool
](
    mut dest: _URIOutput,
    path: ImmSpan[UInt8, _],
    *,
    authority: Bool,
    scheme: Bool = True,
    strict: Bool = False,
) raises URLError:
    if not path:
        return
    var rooted = path[0] == 47
    var start = Int(rooted)
    var stack = List[_Piece]()
    while True:
        var end = start
        while end < len(path) and path[end] != 47:
            end += 1
        var last = end == len(path)
        var dots = _dots(path[start:end], strict)
        # Stack entries always name surviving slices in input order.
        # An unmatched parent cannot cancel a later parent.
        var retain = dots == 0
        if dots == 2:
            if stack and not stack[len(stack) - 1].parent:
                _ = stack.pop()
                if strict and not stack:
                    rooted = True
            elif not strict:
                retain = True
        if retain or (last and stack):
            if len(stack) == Int.max // size_of[_Piece]():
                raise URLError.length_overflow()
            # A terminal dot or canceled parent leaves a directory slash.
            stack.append(
                _Piece(start if retain else end, end, retain and dots == 2)
            )
        if last:
            break
        start = end + 1
    # Keep path text from being parsed as an authority, an absolute
    # path or a scheme on the next parse.
    if rooted:
        dest.put(47)
    if not authority and len(stack) > 1 and stack[0].start == stack[0].end:
        dest.add("./".as_bytes())
    for i in range(len(stack)):
        if i:
            dest.put(47)
        ref part = stack[i]
        if part.parent:
            dest.add("..".as_bytes())
        else:
            var raw = path[part.start : part.end]
            comptime if canonical:
                dest.component[width](
                    raw, escape_colon=not rooted and not scheme and i == 0
                )
            else:
                dest.add(raw)


def normalize_uri[
    width: Int = 1
](data: ImmSpan[UInt8, _]) raises URLError -> String:
    """Return a canonical ASCII URI or relative reference without mutation.

    Fold scheme and host, decode unreserved bytes, uppercase other
    escapes and remove dot segments. Preserve unmatched parents and
    empty delimiters. Validate before emitting. Work and storage O(1+n).
    Scan independent byte runs at widths 1, 2, 4, 8, 16, 32 or 64.
    """
    comptime assert width in (
        1,
        2,
        4,
        8,
        16,
        32,
        64,
    ), "invalid URI normalization width"
    var view = URIView[data.origin, width](data, allow_relative=True)
    var dest = _URIOutput(len(data))
    if view.scheme.present():
        dest.component[width, True](view.scheme.encoded)
        dest.put(58)
    if view.authority.present():
        dest.add("//".as_bytes())
        if view.userinfo.present():
            dest.component[width](view.userinfo.encoded)
            dest.put(64)
        dest.component[width, True](view.host.encoded)
        if view.port.present():
            dest.put(58)
            dest.add(view.port.encoded)
    _reduce_path[width, True](
        dest,
        view.path.encoded,
        authority=view.authority.present(),
        scheme=view.scheme.present(),
    )
    if view.query.present():
        dest.put(63)
        dest.component[width](view.query.encoded)
    if view.fragment.present():
        dest.put(35)
        dest.component[width](view.fragment.encoded)
    return dest.finish()
