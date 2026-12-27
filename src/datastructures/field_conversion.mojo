"""Checked whole-field conversion from borrowed bytes. See docs/field-conversion.md."""

from std.collections import ImmSpan
from std.sys import size_of
from .ascii_trim import trim_ascii_left, trim_ascii_right
from .byte_split import ByteRange
from .decimal import parse_decimal
from .integer_text import parse_integer


union FieldError(Equatable, ImplicitlyCopyable, Writable):
    """Field-relative byte position, possibly the end of the field."""

    case invalid_syntax(Int)
    case trailing_bytes(Int)
    case out_of_range(Int)

    def _shift(self, n: Int) -> Self:
        if case .invalid_syntax(i) = self:
            return Self.invalid_syntax(n + i)
        if case .trailing_bytes(i) = self:
            return Self.trailing_bytes(n + i)
        if case .out_of_range(i) = self:
            return Self.out_of_range(n + i)
        return self


union ColumnError(Equatable, ImplicitlyCopyable, Writable):
    """A size failure or the first invalid zero-based range or field index."""

    case size_overflow()
    case invalid_range(Int)
    case conversion(Int, FieldError)


trait FieldConverter:
    """Convert one complete byte field to an owned result.

    Implement convert without retaining the input or mutating it.
    Report syntax and range failures at a byte offset in 0...len(data).
    Retrieval methods invoke convert exactly once, with constant extra
    work beyond conversion, output and any user-supplied fallback.
    """

    comptime Output: Copyable & Deinitable

    def convert(self, data: ImmSpan[UInt8, _]) raises FieldError -> Self.Output:
        """Consume the entire field or fail with a field-relative offset."""
        ...

    def try_convert(self, data: ImmSpan[UInt8, _]) -> Optional[Self.Output]:
        """Return None on any field error."""
        try:
            return Optional(self.convert(data))
        except:
            return None

    def value_or(
        self, data: ImmSpan[UInt8, _], var fallback: Self.Output
    ) -> Self.Output:
        """Use an already evaluated value on failure."""
        try:
            return self.convert(data)
        except:
            return fallback^

    def value_or_else(
        self, data: ImmSpan[UInt8, _], fallback: Some[def() -> Self.Output]
    ) -> Self.Output:
        """Invoke the fallback once on failure and never on success."""
        try:
            return self.convert(data)
        except:
            return fallback()


def _sign(data: ImmSpan[UInt8, _]) raises FieldError -> Int:
    if not data:
        raise FieldError.invalid_syntax(0)
    var pos = Int(data[0] == 43 or data[0] == 45)
    if pos == len(data) or data[pos] == 43 or data[pos] == 45:
        raise FieldError.invalid_syntax(pos)
    return pos


@fieldwise_init
struct IntegerField[dtype: DType, width: Int = 1](
    FieldConverter, ImplicitlyCopyable
):
    """Whole decimal fields for signed or unsigned 8 to 64 bit integers.

    Accept one optional sign. For unsigned types negate a checked
    magnitude modulo 2^bits, as in Boost.LexicalCast. Use widths
    1, 8, 16 or 32. O(n+1) time and constant space.
    """

    comptime Output = Scalar[Self.dtype]

    def convert(self, data: ImmSpan[UInt8, _]) raises FieldError -> Self.Output:
        """Check the magnitude before reporting unconsumed suffix bytes."""
        var start = _sign(data)
        var minus = data[0] == 45
        var skip = 0 if minus and Self.dtype.is_signed() else start
        var x: Self.Output
        var n: Int
        try:
            x, n = parse_integer[Self.dtype, Self.width](data[skip:])
        except err:
            if case .out_of_range(used) = err:
                raise FieldError.out_of_range(used + skip)
            raise FieldError.invalid_syntax(start)
        if n + skip != len(data):
            raise FieldError.trailing_bytes(n + skip)
        comptime if not Self.dtype.is_signed():
            if minus:
                return Self.Output(0) - x
        return x


@fieldwise_init
struct BooleanField(FieldConverter, ImplicitlyCopyable):
    """A signed decimal zero or a nonnegative one with optional leading zeros.
    """

    comptime Output = Bool

    def convert(self, data: ImmSpan[UInt8, _]) raises FieldError -> Bool:
        """Read the entire field in O(n+1) time and constant space."""
        var i = _sign(data)
        while i < len(data) and data[i] == 48:
            i += 1
        if i == len(data):
            return False
        if data[i] != 49 or data[0] == 45:
            raise FieldError.invalid_syntax(i)
        if i + 1 != len(data):
            raise FieldError.trailing_bytes(i + 1)
        return True


@fieldwise_init
struct RealField(FieldConverter, ImplicitlyCopyable):
    """Finite binary64 from an optionally signed complete decimal."""

    comptime Output = Float64

    def convert(self, data: ImmSpan[UInt8, _]) raises FieldError -> Float64:
        """Round to nearest even. Reject nonzero underflow to zero or overflow.

        Preserve signed zero. O(n+1) time, constant space and no allocation.
        """
        var start = _sign(data)
        var skip = Int(data[0] == 43)
        var x: Float64
        var n: Int
        try:
            x, n = parse_decimal(data[skip:])
        except err:
            if case .out_of_range(used) = err:
                raise FieldError.out_of_range(used + skip)
            raise FieldError.invalid_syntax(start + Int(data[start] == 46))
        if n + skip != len(data):
            raise FieldError.trailing_bytes(n + skip)
        return x


@fieldwise_init
struct TrimmedField[C: FieldConverter & Copyable & Deinitable](
    Copyable, FieldConverter, Movable
):
    """Own a converter. Trim ASCII whitespace and preserve the original offsets.
    """

    comptime Output = Self.C.Output
    var inner: Self.C

    def convert(self, data: ImmSpan[UInt8, _]) raises FieldError -> Self.Output:
        """Use O(n+1) additional time and constant scratch besides the inner call.
        """
        var rest = trim_ascii_left[16](data)
        try:
            return self.inner.convert(trim_ascii_right[16](rest))
        except err:
            raise err._shift(len(data) - len(rest))


def _validate[
    bytes: Int
](size: Int, fields: ImmSpan[ByteRange, _]) raises ColumnError:
    if len(fields) > Int.max // max(1, bytes):
        raise ColumnError.size_overflow()
    for i in range(len(fields)):
        ref r = fields[i]
        if r.start < 0 or r.start > r.stop or r.stop > size:
            raise ColumnError.invalid_range(i)


def convert_column[
    C: FieldConverter, //
](
    data: ImmSpan[UInt8, _], fields: ImmSpan[ByteRange, _], converter: C
) raises ColumnError -> List[Optional[C.Output]]:
    """Return one owned optional per range. Keep order, overlaps and empty ranges.

    Check result storage then every range before the first conversion.
    Borrow without retention. O(n+1) time and output space beyond n calls.
    """
    comptime T = Optional[C.Output]
    _validate[size_of[T]()](len(data), fields)
    var values = List[T](capacity=len(fields))
    for r in fields:
        values.append(converter.try_convert(data[r.start : r.stop]))
    return values^


def require_column[
    C: FieldConverter, //
](
    data: ImmSpan[UInt8, _], fields: ImmSpan[ByteRange, _], converter: C
) raises ColumnError -> List[C.Output]:
    """Own all field results in order or report the first failing index and error.

    Check result storage and all ranges before the first conversion.
    No prefix escapes on failure. O(n+1) time and output space beyond n calls.
    """
    _validate[size_of[C.Output]()](len(data), fields)
    var values = List[C.Output](capacity=len(fields))
    for i in range(len(fields)):
        ref r = fields[i]
        try:
            values.append(converter.convert(data[r.start : r.stop]))
        except err:
            raise ColumnError.conversion(i, err)
    return values^
