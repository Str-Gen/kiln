"""Owned application options. See docs/program-options.md for grammar and precedence."""

from std.collections import Array, ImmSpan
from std.collections.string import Codepoint
from .field_conversion import FieldConverter, FieldError
from .stream_text import LineReader, LineRecord
from ._lane_search import _Hits
from .stable_partition import LanePredicate


enum OptionKind(Equatable, ImplicitlyCopyable, Writable):
    """One explicit value, a zero-token switch, or all explicit values in order.
    """

    case value
    case flag
    case composing


enum OptionStyle(Equatable, ImplicitlyCopyable, Writable):
    """Select exact Unix names, unique prefixes, long-only or slash aliases."""

    case exact
    case guess
    case long_only
    case slash


union OptionError(Equatable, ImplicitlyCopyable, Writable):
    """Argument indices are zero based. Configuration lines start at one."""

    case invalid_layout()
    case invalid_name()
    case invalid_short()
    case duplicate_name()
    case duplicate_short()
    case invalid_declaration()
    case unknown_option(Int)
    case ambiguous_option(Int)
    case missing_value(Int)
    case unexpected_value(Int)
    case unexpected_positional(Int)
    case invalid_escape(Int)
    case unclosed_quote(Int)
    case invalid_config(Int)
    case invalid_flag(Int)
    case too_large()
    case incompatible(Int, Int)
    case repeated(Int, Int)
    case required(Int)
    case absent()
    case index_out_of_range(Int)
    case conversion(Int, FieldError)
    case notification(Int, Int, FieldError)


enum CommandQuoting(Equatable, ImplicitlyCopyable, Writable):
    """Match quote characters and keep empty words, or toggle and skip them."""

    case paired
    case toggle


@fieldwise_init
struct _CommandHit(LanePredicate):
    comptime dtype = DType.uint8

    def matches[width: Int](self, c: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        return c.eq(32) | c.eq(9) | c.eq(34) | c.eq(39) | c.eq(92)


def split_command_line[
    width: Int = 1, quoting: CommandQuoting = CommandQuoting.paired
](text: StringSpan) raises OptionError -> List[String]:
    """Split quoted arguments without shell evaluation, in O(1+B) time and space.

    Borrow B bytes during the call. Return owned words, none for empty.
    Reject bad escapes and, in paired mode, unclosed quotes at their
    opening byte offsets. Use power-of-two widths through 64. See
    docs/program-options.md for separators, escapes and empty words.
    """
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid command width"
    var bytes = text.as_bytes()
    var hits = _Hits[width]()
    var result = List[String]()
    var word = String()
    var quote = UInt8(0)
    var opening = -1
    var piece = 0
    var cursor = 0
    while True:
        var j = hits.next(bytes, cursor, _CommandHit())
        if j == len(bytes):
            break
        var c = bytes[j]
        cursor = j + 1
        if c == 92:
            if cursor == len(bytes):
                raise OptionError.invalid_escape(j)
            word.write(text[byte=piece:j])
            var escaped = bytes[cursor]
            if escaped == 110:
                word.write("\n")
            elif (
                escaped == 32
                or escaped == 9
                or escaped == 34
                or escaped == 39
                or escaped == 92
            ):
                word.write(text[byte = cursor : cursor + 1])
            else:
                raise OptionError.invalid_escape(j)
            cursor += 1
        elif c == 34 or c == 39:
            comptime if quoting == CommandQuoting.paired:
                if quote and quote != c:
                    continue
            word.write(text[byte=piece:j])
            if quote:
                quote = 0
            else:
                opening = j
                quote = c
        else:
            if quote:
                continue
            word.write(text[byte=piece:j])
            if word or (quoting == CommandQuoting.paired and opening >= 0):
                result.append(word^)
                word = String()
            opening = -1
        piece = cursor

    comptime if quoting == CommandQuoting.paired:
        if quote:
            raise OptionError.unclosed_quote(opening)
    word.write(text[byte=piece:])
    if word or (quoting == CommandQuoting.paired and opening >= 0):
        result.append(word^)
    return result^


@fieldwise_init
struct OptionOccurrence(Copyable, Movable):
    """One owned value. An empty name identifies a positional argument."""

    var name: String
    var value: String
    var position: Int
    var _kind: OptionKind


struct OptionSource(Copyable, Movable, Sized):
    """Own canonical occurrences in encounter order, including duplicates."""

    var _entries: List[OptionOccurrence]

    def __init__(out self):
        """Start an empty source in O(1)."""
        self._entries = List[OptionOccurrence]()

    def __len__(self) -> Int:
        """Return the number of occurrences in O(1)."""
        return len(self._entries)

    def __getitem__(
        self, i: Int
    ) raises OptionError -> ref[self._entries[0]] OptionOccurrence:
        """Borrow one occurrence in O(1). Reject indices outside [0,len)."""
        if i < 0 or i >= len(self):
            raise OptionError.index_out_of_range(i)
        return self._entries[i]


@fieldwise_init
struct _Declaration(Copyable, Movable):
    var name: String
    var kind: OptionKind
    var required: Bool
    var fallback: Optional[String]
    var implicit_value: Optional[String]
    var short: UInt8
    var description: String

    def record(self, mut output: OptionSource, var value: String, pos: Int):
        output._entries.append(
            OptionOccurrence(self.name.copy(), value^, pos, self.kind)
        )


struct _Slot(Copyable, Movable):
    var source: Int
    var values: List[String]

    def __init__(out self):
        self.source = -1
        self.values = List[String]()


trait _Notification(Deinitable, Movable):
    comptime Output: Copyable & Deinitable

    def _prepare(
        self,
        names: Dict[String, Int],
        slots: List[_Slot],
        index: Int,
        mut values: List[Self.Output],
    ) raises OptionError -> Bool:
        ...

    def _send(self, values: List[Self.Output], defaulted: Bool):
        ...


@fieldwise_init
struct _Receiver[
    C: FieldConverter & Movable & Deinitable, F: def(List[C.Output], Bool)
](_Notification):
    comptime Output = Self.C.Output
    var _name: String
    var _converter: Self.C
    var _callback: Self.F

    def _prepare(
        self,
        names: Dict[String, Int],
        slots: List[_Slot],
        index: Int,
        mut values: List[Self.Output],
    ) raises OptionError -> Bool:
        var id = names.get(self._name, -1)
        if id < 0:
            return False
        ref slot = slots[id]
        values.reserve(len(slot.values))
        for j in range(len(slot.values)):
            try:
                values.append(
                    self._converter.convert(slot.values[j].as_bytes())
                )
            except err:
                raise OptionError.notification(index, j, err)
        return slot.source < 0

    def _send(self, values: List[Self.Output], defaulted: Bool):
        self._callback(values, defaulted)


def on_option[
    C: FieldConverter & Movable & Deinitable, F: def(List[C.Output], Bool)
](name: StringSpan, var converter: C, var callback: F) -> _Receiver[C, F]:
    """Bind a name, converter and typed callback for OptionValues.notify.

    Copy name and move both inputs. O(1 + name bytes) time and space
    plus moves. Keep any captures live. An empty name never fires.
    """
    return {String(name), converter^, callback^}


struct OptionValues(Copyable, Movable):
    """Resolved values owned independently of schema and sources.

    Each name lookup takes expected O(1 + name bytes) time and
    temporary space. Use canonical long names without leading dashes.
    """

    var positionals: List[String]
    var _names: Dict[String, Int]
    var _slots: List[_Slot]

    def __init__(out self):
        """Create empty values with no positionals in O(1)."""
        self.positionals = List[String]()
        self._names = Dict[String, Int]()
        self._slots = List[_Slot]()

    def count(self, name: StringSpan) -> Int:
        """Return the number of values. Unknown or absent names have zero."""
        var i = self._names.get(String(name), -1)
        return 0 if i < 0 else len(self._slots[i].values)

    def defaulted(self, name: StringSpan) -> Bool:
        """Return true for a present value supplied by a declaration."""
        var i = self._names.get(String(name), -1)
        return (
            i >= 0 and self._slots[i].source < 0 and Bool(self._slots[i].values)
        )

    def value(
        self, name: StringSpan, index: Int = 0
    ) raises OptionError -> ref[self._slots[0].values[0]] String:
        """Borrow a value. Check presence before the zero-based occurrence."""
        var i = self._names.get(String(name), -1)
        if i < 0 or not self._slots[i].values:
            raise OptionError.absent()
        ref items = self._slots[i].values
        if index < 0 or index >= len(items):
            raise OptionError.index_out_of_range(index)
        return items[index]

    def read[
        C: FieldConverter
    ](
        self, name: StringSpan, converter: C, index: Int = 0
    ) raises OptionError -> C.Output:
        """Convert a present value once. Preserve occurrence and byte offsets.
        """
        ref text = self.value(name, index)
        try:
            return converter.convert(text.as_bytes())
        except err:
            raise OptionError.conversion(index, err)

    def notify[
        *Bs: _Notification
    ](self, *bindings: *Bs) raises OptionError -> Int:
        """Convert all present bindings, then call each once in supplied order.

        Borrow bindings and pass each callback a borrowed list and
        default status. Return the number invoked. Skip missing names.
        Empty input makes no calls. A conversion error prevents all
        delivery. Expected linear cost in names, bindings and matching
        values plus conversions and calls. See docs/program-options.md.
        """
        comptime Items[
            B: _Notification
        ]: Movable & Deinitable & Defaultable = List[B.Output]
        var values = Tuple[*Bs.Map[Items]()]()
        var flags = Array[Bool, Bs.length](fill=False)
        # Keep each list at its own static type. Finish the full batch
        # before any observer can see an earlier successful conversion.
        comptime for i in range(Bs.length):
            ref items = rebind[List[Bs[i].Output]](values[i])
            flags[i] = bindings[i]._prepare(self._names, self._slots, i, items)
        var calls = 0
        comptime for j in range(Bs.length):
            ref ready = rebind[List[Bs[j].Output]](values[j])
            if ready:
                bindings[j]._send(ready, flags[j])
                calls += 1
        return calls


def _letter(c: UInt8) -> Bool:
    var folded = c | 32
    return folded >= 97 and folded <= 122


def _name(name: StringSpan) -> Bool:
    var start = True
    for b in name.as_bytes():
        if start:
            if not _letter(b):
                return False
        elif not (
            _letter(b) or (48 <= b and b <= 57) or b == 45 or b == 95 or b == 46
        ):
            return False
        start = b == 46
    return not start


@inline(.always)
def _alias_prefix[style: OptionStyle](prefix: UInt8) -> Bool:
    comptime if style == OptionStyle.long_only:
        return False
    elif style == OptionStyle.slash:
        return prefix == 47
    else:
        return prefix == 45


def _next[
    style: OptionStyle
](
    args: ImmSpan[String, _], mut i: Int, implicit_value: Optional[String]
) raises OptionError -> String:
    if i + 1 < len(args):
        ref token = args[i + 1]
        var b = token.as_bytes()
        if len(b) < 2 or not (
            (b[0] == 45 and b[1] == 45)
            or (_alias_prefix[style](b[0]) and _letter(b[1]))
        ):
            i += 1
            return token.copy()
    # Leave an option-looking token for the next parse step, including
    # the terminator. An empty implicit string is still a supplied value.
    if implicit_value:
        return implicit_value.value().copy()
    raise OptionError.missing_value(i)


def _flag(text: StringSpan, line: Int) raises OptionError -> String:
    var v = text.lower()
    if not v or v == "1" or v == "yes" or v == "true" or v == "on":
        return String("1")
    if v == "0" or v == "no" or v == "false" or v == "off":
        return String("0")
    raise OptionError.invalid_flag(line)


@fieldwise_init
struct _Positional(ImplicitlyCopyable):
    var rule: Int
    var count: Int


@inline(.always)
def _blank(c: UInt8) -> Bool:
    return c == 32 or c == 9 or c == 10 or c == 13


def _pad(mut out: String, n: Int):
    for _ in range(n):
        out.write(" ")


def _describe(
    mut out: String, text: StringSpan, label: Int, indent: Int, width: Int
):
    var raw = text.as_bytes()
    var i = 0
    var col = 0
    while i < len(raw):
        if _blank(raw[i]):
            i += 1
            continue
        var start = i
        while i < len(raw) and not _blank(raw[i]):
            i += 1
        var word = text[byte=start:i]
        var count = word.count_codepoints()
        if not col:
            # Delay padding until a real word appears.
            if label >= indent:
                out.write("\n")
                _pad(out, indent)
            else:
                _pad(out, indent - label)
            col = indent
        elif count >= width - col:
            out.write("\n")
            _pad(out, indent)
            col = indent
        else:
            out.write(" ")
            col += 1
        if count <= width - col:
            out.write(word)
            col += count
        else:
            for c in word.codepoints():
                if col == width:
                    out.write("\n")
                    _pad(out, indent)
                    col = indent
                out.append(c)
                col += 1


struct OptionSchema(Copyable, Movable, Sized):
    """Declare options, parse independent sources and resolve by priority.

    Own the declarations in insertion order. Each parser borrows its
    input only for the call and returns a fresh, independent source.
    Costs assume expected dictionary lookups. See docs/program-options.md.
    """

    var _rules: List[_Declaration]
    var _names: Dict[String, Int]
    var _short: Dict[UInt8, Int]
    var _positions: List[_Positional]

    def __init__(out self):
        """Create an empty schema in O(1)."""
        self._rules = List[_Declaration]()
        self._names = Dict[String, Int]()
        self._short = Dict[UInt8, Int]()
        self._positions = List[_Positional]()

    def __len__(self) -> Int:
        """Return the declaration count in O(1)."""
        return len(self._rules)

    def contains(self, name: StringSpan) -> Bool:
        """Check a canonical long name in expected O(1 + name bytes)."""
        return String(name) in self._names

    def add(
        mut self,
        name: StringSpan,
        short: StringSpan = "",
        *,
        kind: OptionKind = OptionKind.value,
        required: Bool = False,
        var default_value: Optional[String] = None,
        var implicit_value: Optional[String] = None,
        description: StringSpan = "",
    ) raises OptionError:
        """Own one declaration after all checks, preserving prior rules on error.

        Use ASCII dotted names and an optional one-letter alias.
        A flag defaults to zero and rejects implicit values. Required
        values cannot have defaults. A bare option lacking a following
        value uses implicit_value, even if it is an empty string.
        Copy the description. Expected amortized O(1 + name and
        description bytes), excluding the input value.
        """
        if not _name(name):
            raise OptionError.invalid_name()
        var b = short.as_bytes()
        if b and (len(b) != 1 or not _letter(b[0])):
            raise OptionError.invalid_short()
        if (
            kind == OptionKind.flag
            and (required or default_value or implicit_value)
        ) or (required and default_value):
            raise OptionError.invalid_declaration()
        var key = String(name)
        if key in self._names:
            raise OptionError.duplicate_name()
        if b and b[0] in self._short:
            raise OptionError.duplicate_short()
        if kind == OptionKind.flag:
            default_value = String("0")
        if b:
            self._short[b[0]] = len(self)
        self._names[key.copy()] = len(self)
        self._rules.append(
            _Declaration(
                key^,
                kind,
                required,
                default_value^,
                implicit_value^,
                b[0] if b else UInt8(0),
                String(description),
            )
        )

    def help_text(
        self, *, width: Int = 80, column: Int = 0
    ) raises OptionError -> String:
        """Return owned help in declaration order. Empty schema gives "".

        Require width >= 2 and 0 <= column < width. Zero chooses the
        smaller of 24 and half the width. Wrap descriptions by code
        point, keeping labels intact. O(1+B+R) time and O(1+R) space
        for B input and R output bytes. See docs/program-options.md.
        """
        if width < 2 or column < 0 or column >= width:
            raise OptionError.invalid_layout()
        var indent = column if column else min(24, width // 2)
        var out = String()
        for rule in self._rules:
            var start = out.byte_length()
            if rule.short:
                out.write("  -")
                out.append(Codepoint(rule.short))
                out.write(" [ --", rule.name, " ]")
            else:
                out.write("  --", rule.name)
            if rule.kind != OptionKind.flag:
                out.write(" [arg]" if rule.implicit_value else " arg")
            # Labels are ASCII, so byte length equals the column count.
            var length = out.byte_length() - start
            _describe(out, rule.description, length, indent, width)
            out.write("\n")
        return out^

    def positional(
        mut self, name: StringSpan, count: Int = 1
    ) raises OptionError:
        """Bind count positional tokens, or all remaining tokens with -1.

        Require a declared non-flag, a positive count or -1 and no
        prior catch-all. Otherwise raise invalid_declaration without
        editing. Expected amortized O(1 + name bytes), O(1) stored.
        """
        var id = self._names.get(String(name), -1)
        if (
            id < 0
            or self._rules[id].kind == OptionKind.flag
            or (count != -1 and count <= 0)
            or (
                self._positions
                and self._positions[len(self._positions) - 1].count == -1
            )
        ):
            raise OptionError.invalid_declaration()
        self._positions.append(_Positional(id, count))

    def _long[
        style: OptionStyle
    ](self, name: StringSpan, pos: Int) raises OptionError -> Int:
        var id = self._names.get(String(name), -1)
        if id >= 0:
            return id
        comptime if style == OptionStyle.guess:
            if name:
                for i in range(len(self._rules)):
                    if self._rules[i].name.startswith(name):
                        if id >= 0:
                            raise OptionError.ambiguous_option(pos)
                        id = i
                if id >= 0:
                    return id
        raise OptionError.unknown_option(pos)

    def command_line[
        style: OptionStyle = OptionStyle.exact
    ](self, args: ImmSpan[String, _]) raises OptionError -> OptionSource:
        """Parse arguments excluding argv[0]. A bare -- ends option recognition.

        Group dash flags by default. The first value-taking alias consumes
        the rest of that token or the following argument.
        With bindings, assign only positional tokens and reject excess.
        Empty input gives an empty source. Expected linear time in
        input and expanded output size, plus a linear declaration scan
        per nonexact prefix in guess mode. See docs/program-options.md.
        """
        var outbox = OptionSource()
        var i = 0
        var positional = False
        var binding = 0
        var used = 0
        while i < len(args):
            var pos = i
            var token = StringSpan(args[i])
            var bytes = token.as_bytes()
            var is_long = len(bytes) >= 2 and bytes[0] == 45 and bytes[1] == 45
            if (
                positional
                or len(bytes) < 2
                or (not is_long and not _alias_prefix[style](bytes[0]))
            ):
                if not self._positions:
                    outbox._entries.append(
                        OptionOccurrence(
                            String(), String(token), i, OptionKind.value
                        )
                    )
                elif binding == len(self._positions):
                    raise OptionError.unexpected_positional(pos)
                else:
                    # Store counts as runs. A catch-all never advances.
                    var spec = self._positions[binding]
                    self._rules[spec.rule].record(outbox, String(token), pos)
                    used += 1
                    if used == spec.count:
                        binding += 1
                        used = 0
            elif token == "--":
                positional = True
            elif is_long:
                var end = token.find("=").or_else(len(bytes))
                var id = self._long[style](token[byte=2:end], pos)
                ref rule = self._rules[id]
                if rule.kind == OptionKind.flag:
                    if end < len(bytes):
                        raise OptionError.unexpected_value(pos)
                    rule.record(outbox, String("1"), pos)
                elif end < len(bytes):
                    if end + 1 == len(bytes):
                        raise OptionError.missing_value(pos)
                    rule.record(outbox, String(token[byte = end + 1 :]), pos)
                else:
                    rule.record(
                        outbox, _next[style](args, i, rule.implicit_value), pos
                    )
            else:
                for j in range(1, len(bytes)):
                    var id = self._short.get(bytes[j], -1)
                    if id < 0:
                        raise OptionError.unknown_option(pos)
                    ref rule = self._rules[id]
                    if rule.kind == OptionKind.flag:
                        comptime if style == OptionStyle.slash:
                            if j + 1 < len(bytes):
                                raise OptionError.unexpected_value(pos)
                        rule.record(outbox, String("1"), pos)
                        continue
                    if j + 1 < len(bytes):
                        rule.record(outbox, String(token[byte = j + 1 :]), pos)
                    else:
                        rule.record(
                            outbox,
                            _next[style](args, i, rule.implicit_value),
                            pos,
                        )
                    break
            i += 1
        return outbox^

    def _line(
        self,
        text: StringSpan,
        number: Int,
        mut prefix: String,
        mut result: OptionSource,
    ) raises OptionError:
        var n = text.find("#").or_else(text.byte_length())
        var row = text[byte=:n].strip(" \t")
        if not row:
            return
        if row.startswith("["):
            if not row.endswith("]"):
                raise OptionError.invalid_config(number)
            var k = row.byte_length() - 1
            if row.as_bytes()[k - 1] == 46:
                k -= 1
            var section = row[byte=1:k]
            if not _name(section):
                raise OptionError.invalid_config(number)
            prefix = String(section) + "."
            return
        var delimiter = row.find("=").or_else(-1)
        if delimiter <= 0:
            raise OptionError.invalid_config(number)
        var key = row[byte=:delimiter].strip(" \t")
        if not _name(key):
            raise OptionError.invalid_config(number)
        var raw = row[byte = delimiter + 1 :].strip(" \t")
        self._setting(prefix + String(key), raw, number, result)

    def _setting(
        self, key: String, raw: StringSpan, pos: Int, mut result: OptionSource
    ) raises OptionError:
        var id = self._names.get(key, -1)
        if id < 0:
            raise OptionError.unknown_option(pos)
        ref rule = self._rules[id]
        if rule.kind == OptionKind.flag:
            rule.record(result, _flag(raw, pos), pos)
        else:
            rule.record(result, String(raw), pos)

    def environment(
        self, entries: ImmSpan[Tuple[String, String], _], prefix: StringSpan
    ) raises OptionError -> OptionSource:
        """Read explicit pairs, using a case-sensitive prefix and ASCII suffix.

        Ignore unrelated keys and empty suffixes. Lowercase each remaining
        name, keeping values verbatim except for flag normalization. Reject
        unknown options and bad flags at the original zero-based position.
        Borrow only for the call. Expected linear cost in input bytes plus
        pair count. Empty input yields an empty source.
        """
        var result = OptionSource()
        var start = prefix.byte_length()
        for i in range(len(entries)):
            ref key = entries[i][0]
            if key.byte_length() <= start or not key.startswith(prefix):
                continue
            var suffix = key[byte=start:]
            if not _name(suffix):
                raise OptionError.unknown_option(i)
            self._setting(suffix.lower(), entries[i][1], i, result)
        return result^

    def environment(
        self,
        entries: ImmSpan[Tuple[String, String], _],
        *,
        map_name: Some[def(String) raises -> Optional[String]],
    ) raises -> OptionSource:
        """Map names in order. Skip absent and empty names returned by map_name.

        Call once for each reached pair, stopping on error. Keep previous
        callback effects. Use exact declared names and F373 flag rules.
        Expected linear cost in input and mapped bytes plus entry count
        and calls. Empty returns an empty source. No borrows escape.
        """
        var result = OptionSource()
        for i in range(len(entries)):
            var key = map_name(entries[i][0])
            if not key:
                continue
            if key.value().byte_length():
                self._setting(key.value(), entries[i][1], i, result)
        return result^

    def config(self, source: StringSpan) raises OptionError -> OptionSource:
        """Read assignments, sections and # comments from borrowed text.

        LF, CR and CRLF count as one line break. Preserve repeated keys
        and empty values. Expected linear cost in input and expanded text.
        """
        var result = OptionSource()
        var prefix = String()
        var number = 0
        var failure = Optional[OptionError]()

        def visit(
            line: LineRecord,
        ) {self, source, mut number, mut failure, mut prefix, mut result}:
            if not failure:
                number += 1
                try:
                    self._line(
                        source[byte = line.start : line.start + len(line.data)],
                        number,
                        prefix,
                        result,
                    )
                except e:
                    failure = e

        var reader = LineReader()
        try:
            reader.feed(source.as_bytes(), visit)
            reader.finish(visit)
        except:
            raise OptionError.too_large()
        if failure:
            raise failure.value()
        return result^

    def resolve(
        self, sources: ImmSpan[OptionSource, _]
    ) raises OptionError -> OptionValues:
        """Resolve from highest priority to lowest into new owned values.

        The first explicit source wins for a flag or single value.
        Repetition there is an error. Concatenate composing options and
        positionals in order. Apply defaults and check required names last.
        Expected linear cost in schema, sources and result size.
        """
        var result = OptionValues()
        result._names = self._names.copy()
        result._slots.reserve(len(self))
        for _ in range(len(self)):
            result._slots.append(_Slot())
        for s in range(len(sources)):
            for item in sources[s]._entries:
                if not item.name:
                    result.positionals.append(item.value.copy())
                    continue
                var id = self._names.get(item.name, -1)
                if id < 0 or self._rules[id].kind != item._kind:
                    raise OptionError.incompatible(s, item.position)
                ref slot = result._slots[id]
                if item._kind != OptionKind.composing and slot.source >= 0:
                    if slot.source == s:
                        raise OptionError.repeated(s, item.position)
                    continue
                slot.source = s
                slot.values.append(item.value.copy())
        for i in range(len(self)):
            ref rule = self._rules[i]
            ref slot = result._slots[i]
            if slot.source < 0:
                if rule.required:
                    raise OptionError.required(i)
                if rule.fallback:
                    slot.values.append(rule.fallback.value().copy())
        return result^
