"""Typed byte parser values. See docs/parse-attributes.md."""
from std.builtin.variadics import TypeList
from std.collections import ImmSpan
from .byte_split import ByteRange
from .byte_parser import (
    ByteParser,
    ByteBetween,
    ByteClass,
    byte_repeat,
    _WIDTH,
    _check_width,
    ByteParserError,
    ByteParse,
    ParseExpectation,
    parse_prefix,
)


@fieldwise_init
struct AttributeResult[T: Movable & Deinitable](Boolable, Movable):
    """Match diagnostic and, only on success, its owned attribute.

    Moving out of value leaves the diagnostic intact. No input borrow.
    Storage and move or drop costs include one optional T.
    """

    var result: ByteParse
    var value: Optional[Self.T]

    @staticmethod
    def match(end: Int, var value: Self.T) -> Self:
        """Own a success at the exclusive byte end, possibly empty. O(1) plus moves.
        """
        return Self(ByteParse(end), Optional[Self.T](value^))

    @staticmethod
    def miss(failure: ByteParse) -> Self:
        """Keep a required unsuccessful diagnostic without a value. O(1)."""
        return Self(failure, None)

    def __bool__(self) -> Bool:
        """Return the original success flag in O(1), even after take()."""
        return Bool(self.result)


trait AttributeParser(ByteParser):
    """A byte parser producing one owned attribute on success."""

    comptime Attribute: Movable & Deinitable

    def read(
        self, data: ImmSpan[UInt8, _], start: Int
    ) raises ByteParserError -> AttributeResult[Self.Attribute]:
        """Attempt one prefix from a valid byte position, borrowing data.

        Return positions in start...len(data), with an attribute iff
        successful. Callers use parse_attribute to check both conditions.
        """
        ...

    def step(
        self, data: ImmSpan[UInt8, _], start: Int
    ) raises ByteParserError -> ByteParse:
        """Recognize by one checked read, discarding the owned attribute."""
        return parse_attribute(self, data, start).result


def parse_attribute[
    P: AttributeParser
](
    parser: P, data: ImmSpan[UInt8, _], start: Int = 0, *, entire: Bool = False
) raises ByteParserError -> AttributeResult[P.Attribute]:
    """Attempt a checked match, with no retained borrow of parser or input.

    Require 0 <= start <= len(data). Empty matches are valid. With
    entire=True, reject leftover bytes and drop the partial attribute.
    O(1) overhead beyond one read and value moves or destruction.
    """
    if start < 0 or start > len(data):
        raise ByteParserError.invalid_start
    var parsed = parser.read(data, start)
    var end = parsed.result.offset
    if end < start or end > len(data) or Bool(parsed.value) != Bool(parsed):
        raise ByteParserError.invalid_result
    if entire and parsed and end != len(data):
        return AttributeResult[P.Attribute].miss(
            ByteParse(end, ParseExpectation.end_of_input)
        )
    return parsed^


def parse_attribute[
    P: AttributeParser
](
    parser: P, text: StringSpan, start: Int = 0, *, entire: Bool = False
) raises ByteParserError -> AttributeResult[P.Attribute]:
    """Use parse_attribute on the borrowed UTF-8 bytes with the same bounds."""
    return parse_attribute(parser, text.as_bytes(), start, entire=entire)


def parse_attribute_next[
    P: AttributeParser
](
    mut cursor: Int, parser: P, data: ImmSpan[UInt8, _], *, entire: Bool = False
) raises ByteParserError -> AttributeResult[P.Attribute]:
    """Use parse_attribute at cursor, updating it only on successful return.

    Same costs and bounds. An empty success leaves the cursor unchanged.
    """
    var parsed = parse_attribute(parser, data, cursor, entire=entire)
    if parsed:
        cursor = parsed.result.offset
    return parsed^


def parse_attribute_next[
    P: AttributeParser
](
    mut cursor: Int, parser: P, text: StringSpan, *, entire: Bool = False
) raises ByteParserError -> AttributeResult[P.Attribute]:
    """Use parse_attribute_next on UTF-8 bytes with the same cursor contract."""
    return parse_attribute_next(cursor, parser, text.as_bytes(), entire=entire)


trait ByteDecoder(Deinitable, Movable):
    """Take a recognized byte range to an owned value."""

    comptime Value: Movable & Deinitable

    def decode(
        self, data: ImmSpan[UInt8, _], hit: ByteRange
    ) raises ByteParserError -> Self.Value:
        """Project a valid half-open range, possibly empty. Do not retain data.
        """
        ...


@fieldwise_init
struct _Range(ByteDecoder):
    comptime Value = ByteRange

    def decode(
        self, data: ImmSpan[UInt8, _], hit: ByteRange
    ) raises ByteParserError -> ByteRange:
        return hit


@fieldwise_init
struct _Capture[P: ByteParser, D: ByteDecoder](AttributeParser):
    comptime Attribute = Self.D.Value
    var parser: Self.P
    var decoder: Self.D

    def read(
        self, data: ImmSpan[UInt8, _], start: Int
    ) raises ByteParserError -> AttributeResult[Self.Attribute]:
        var status = parse_prefix(self.parser, data, start)
        if not status:
            return AttributeResult[Self.Attribute].miss(status)
        var value = self.decoder.decode(data, ByteRange(start, status.offset))
        return AttributeResult[Self.Attribute].match(status.offset, value^)


def byte_capture[P: ByteParser](var parser: P) -> _Capture[P, _Range]:
    """Own parser and capture its half-open byte offsets, including empty hits.

    O(1) setup beyond moves. O(1) work and space per match beyond parser.
    """
    return _Capture[P, _Range](parser^, _Range())


def byte_capture[
    P: ByteParser, D: ByteDecoder
](var parser: P, var decoder: D) -> _Capture[P, D]:
    """Own both arguments and decode each success, even an empty one, once.

    O(1) setup beyond moves. Parsing adds the decoder and value costs.
    """
    return _Capture[P, D](parser^, decoder^)


comptime _Stored[
    P: AttributeParser
]: Movable & Deinitable & Defaultable = Optional[P]


@fieldwise_init
struct _Sequence[*Ps: AttributeParser](AttributeParser):
    comptime _Type[P: AttributeParser]: Movable & Deinitable = P.Attribute
    comptime _Slot[
        P: AttributeParser
    ]: Movable & Deinitable & Defaultable = Optional[P.Attribute]
    comptime Attribute = Tuple[*Self.Ps.Map[Self._Type]()]
    comptime _Slots = Tuple[*Self.Ps.Map[Self._Slot]()]
    var parsers: Tuple[*Self.Ps]

    def read(
        self, data: ImmSpan[UInt8, _], start: Int
    ) raises ByteParserError -> AttributeResult[Self.Attribute]:
        var slots = Self._Slots()
        var pos = start
        # The first i slots own exactly the successfully matched prefix.
        comptime for i in range(Self.Ps.length):
            var item = parse_attribute_next(pos, self.parsers[i], data)
            if not item:
                return AttributeResult[Self.Attribute].miss(item.result)
            rebind[Optional[Self.Ps[i].Attribute]](slots[i]) = Optional[
                Self.Ps[i].Attribute
            ](item.value.take())

        def take[i: Int]() {mut slots} -> Self.Attribute.Ts[i]:
            ref slot = rebind[Optional[Self.Attribute.Ts[i]]](slots[i])
            return slot.take()

        var values = Self.Attribute(init_with=take)
        return AttributeResult[Self.Attribute].match(pos, values^)


def attribute_sequence[
    *Ps: AttributeParser
](var *parsers: *Ps) -> _Sequence[*Ps]:
    """Own the rules and collect a tuple on complete success in input order.

    Zero children give an empty tuple at the start. Drop the matched
    prefix on failure. O(k) setup and parsing overhead for k children,
    plus attempted work and storage, move and drop costs of the fields.
    """
    var slots = Tuple[*Ps.Map[_Stored]()]()

    def store[i: Int](var rule: Ps[i]) {mut slots}:
        rebind[Optional[Ps[i]]](slots[i]) = Optional[Ps[i]](rule^)

    parsers^.consume_elements(store)

    def take[i: Int]() {mut slots} -> Ps[i]:
        ref slot = rebind[Optional[Ps[i]]](slots[i])
        return slot.take()

    return _Sequence[*Ps](Tuple[*Ps](init_with=take))


@fieldwise_init
struct _First[A: AttributeParser, B: AttributeParser](AttributeParser):
    comptime Attribute = Self.A.Attribute
    var a: Self.A
    var b: Self.B

    def read(
        self, data: ImmSpan[UInt8, _], start: Int
    ) raises ByteParserError -> AttributeResult[Self.Attribute]:
        comptime assert (
            Self.A.Attribute == Self.B.Attribute
        ), "different attribute types"
        var left = parse_attribute(self.a, data, start)
        if left:
            return left^
        var right = parse_attribute(self.b, data, start)
        if right or right.result.offset > left.result.offset:
            return rebind_var[AttributeResult[Self.Attribute]](right^)
        return left^


def attribute_first[
    A: AttributeParser, B: AttributeParser
](var left: A, var right: B) -> _First[A, B]:
    """Own two rules with the same attribute type. Take the first success.

    Empty successes count. Try right only after mismatch at left and
    prefer farther failures, ties left. Constant overhead plus moves,
    drops and the costs of attempted rules.
    """
    comptime assert A.Attribute == B.Attribute, "different attribute types"
    return _First[A, B](left^, right^)


@fieldwise_init
struct _Optional[P: AttributeParser](AttributeParser):
    comptime Attribute = Optional[Self.P.Attribute]
    var child: Self.P

    def read(
        self, data: ImmSpan[UInt8, _], start: Int
    ) raises ByteParserError -> AttributeResult[Self.Attribute]:
        var item = parse_attribute(self.child, data, start)
        if not item:
            return AttributeResult[Self.Attribute].match(
                start, Self.Attribute()
            )
        var value = Self.Attribute(item.value.take())
        return AttributeResult[Self.Attribute].match(item.result.offset, value^)


def attribute_optional[P: AttributeParser](var parser: P) -> _Optional[P]:
    """Own parser and capture a successful value in an Optional.

    Missing fields succeed at the start with None. Empty hits are
    present. Errors propagate. O(1) setup and matching overhead plus
    moves, one child attempt and space for its optional value.
    """
    return _Optional[P](parser^)


def _units[
    P: ByteParser & Copyable, //, width: Int
](
    parser: P, data: ImmSpan[UInt8, _], start: Int, lo: Int, hi: Int
) raises ByteParserError -> AttributeResult[List[ByteRange]]:
    # Only for raw one-byte captures. Reuse recognition and its exact
    # diagnostic before allocating any result storage.
    var scan = byte_repeat[width](parser.copy(), minimum=lo, maximum=hi)
    var result = parse_prefix(scan, data, start)
    if not result:
        return AttributeResult[List[ByteRange]].miss(result)
    var spans = List[ByteRange](capacity=result.offset - start)
    for i in range(start, result.offset):
        spans.append(ByteRange(i, i + 1))
    return AttributeResult[List[ByteRange]].match(result.offset, spans^)


@fieldwise_init
struct _Repeat[P: AttributeParser, width: Int](AttributeParser):
    comptime Attribute = List[Self.P.Attribute]
    var child: Self.P
    var lo: Int
    var hi: Int

    def read(
        self, data: ImmSpan[UInt8, _], start: Int
    ) raises ByteParserError -> AttributeResult[Self.Attribute]:
        comptime if Self.width > 1:
            comptime Units = TypeList.Of[
                Trait=ByteParser & Copyable, ByteBetween, ByteClass
            ]()
            comptime for i in range(Units.length):
                comptime T = Units[i]
                comptime if Self.P == _Capture[T, _Range]:
                    ref raw = rebind[_Capture[T, _Range]](self.child)
                    return rebind_var[AttributeResult[Self.Attribute]](
                        _units[Self.width](
                            raw.parser, data, start, self.lo, self.hi
                        )
                    )
        var values = Self.Attribute()
        var pos = start
        while len(values) < self.hi:
            var item = parse_attribute(self.child, data, pos)
            if not item:
                if len(values) < self.lo:
                    return AttributeResult[Self.Attribute].miss(item.result)
                break
            if pos == item.result.offset:
                raise ByteParserError.no_progress
            pos = item.result.offset
            values.append(item.value.take())
        return AttributeResult[Self.Attribute].match(pos, values^)


def attribute_repeat[
    P: AttributeParser, //, width: Int = _WIDTH
](
    var parser: P, *, minimum: Int = 0, maximum: Int = Int.max
) raises ByteParserError -> _Repeat[P, width]:
    """Own parser and greedily collect its attributes up to the maximum.

    Require nonnegative ordered limits. Zero maximum makes no attempt.
    Empty success raises no_progress. Mismatch below minimum fails with
    no partial list. O(1) setup beyond moves. O(1+k) list work and space
    for k hits plus child attempts and the costs of attribute operations.
    """
    _check_width[width]()
    if minimum < 0 or maximum < minimum:
        raise ByteParserError.invalid_count
    return _Repeat[P, width](parser^, minimum, maximum)
