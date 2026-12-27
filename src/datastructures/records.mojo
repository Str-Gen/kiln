"""Atomic, checked binary record operations. See docs/records.md."""

from std.collections import Array, ImmSpan, MutSpan
from std.sys import Endian, bit_width_of
from .endian import EndianError, load_integer, store_integer
from .endian_batch import _validate_fields, _store_fields, load_integers


comptime _Length[bits: Int] = DType.uint16 if bits == 16 else (
    DType.uint32 if bits <= 32 else DType.uint64
)


struct RecordWriter(Movable, Sized):
    """Bounded staging for a single RecordCursor.write_record callback.

    Accumulate fields in order. Never retain their sources. A failed
    operation preserves preceding staged bytes. Propagate any error to
    discard the whole record. O(b+1) total space for b staged bytes.
    """

    var _limit: Int
    var _bytes: List[UInt8]

    def __init__(out self, *, limit: Int) raises EndianError:
        """Create empty scratch in O(1). Reject negative limits."""
        if limit < 0:
            raise EndianError.out_of_bounds
        self._limit = limit
        self._bytes = List[UInt8]()

    def __len__(self) -> Int:
        """Return the number of staged bytes in O(1)."""
        return len(self._bytes)

    def write[
        dtype: DType, order: Endian, *, bits: Int = bit_width_of[dtype]()
    ](mut self, value: Scalar[dtype]) raises EndianError:
        """Append one field with the widths and checks of store_integer.

        Require space before testing the field range. O(1) amortized,
        O(b+1) worst case on growth. No change on error.
        """
        comptime width = bits // 8
        if width > self._limit - len(self):
            raise EndianError.out_of_bounds
        var field = Array[UInt8, width](fill=0)
        store_integer[dtype, order, bits=bits](Span(field), value)
        self._bytes.extend(Span(field))

    def write_many[
        dtype: DType,
        order: Endian,
        width: Int = 1,
        *,
        bits: Int = bit_width_of[dtype](),
    ](mut self, values: ImmSpan[Scalar[dtype], _]) raises EndianError:
        """Stage n consecutive fields using store_integers formats and checks.

        Check room before any field ranges. No changes on failure or
        empty input. No retained borrow. O(n+1) amortized, O(n+b+1)
        on growth with b previous bytes, O(width) temporary values.
        """
        var start = len(self)
        _validate_fields[dtype, bits, width](values, self._limit - start)
        self._bytes.resize(start + len(values) * (bits // 8), fill=0)
        _store_fields[dtype, order, bits, width](self._bytes, values, start)

    def write_payload[
        order: Endian, *, bits: Int = 32
    ](mut self, payload: ImmSpan[UInt8, _]) raises EndianError:
        """Append an unsigned byte length then a copy of the payload.

        Empty writes only the prefix. Check total space before length range.
        No change on error. O(n+1) amortized, O(n+b+1) on buffer growth.
        """
        comptime assert bits in (16, 24, 32, 40, 48, 56, 64)
        if len(payload) > self._limit - len(self) - bits // 8:
            raise EndianError.out_of_bounds
        comptime if bits < 64:
            if len(payload) >= 1 << bits:
                raise EndianError.out_of_range
        self.write[_Length[bits], order, bits=bits](
            Scalar[_Length[bits]](len(payload))
        )
        self._bytes.extend(payload)


struct RecordCursor(Copyable, Movable):
    """A byte offset with no retained buffer. O(1) independent copies.

    Supply spans with the same base throughout a record. Offsets are
    relative to the span. Propagate callback failures to roll back the
    cursor and any staged bytes. Other callback side effects are outside
    the transaction. Do not replace the supplied cursor or writer.
    """

    var _offset: Int

    def __init__(out self):
        """Start at byte zero in O(1)."""
        self._offset = 0

    def __init__(out self, offset: Int) raises EndianError:
        """Start at a nonnegative offset in O(1). Check upper bound on use."""
        if offset < 0:
            raise EndianError.out_of_bounds
        self._offset = offset

    def position(self) -> Int:
        """Return the next byte offset in O(1)."""
        return self._offset

    def read[
        dtype: DType, order: Endian, *, bits: Int = bit_width_of[dtype]()
    ](mut self, data: ImmSpan[UInt8, _]) raises EndianError -> Scalar[dtype]:
        """Borrow and read one field in O(1), advancing only on success.

        Same widths and ranges as load_integer. Missing bytes, including
        empty input, raise out_of_bounds. The returned scalar is independent.
        """
        var result = load_integer[dtype, order, bits=bits](data, self._offset)
        self._offset += bits // 8
        return result

    def read_many[
        dtype: DType,
        order: Endian,
        width: Int = 1,
        *,
        bits: Int = bit_width_of[dtype](),
    ](mut self, data: ImmSpan[UInt8, _], count: Int) raises EndianError -> List[
        Scalar[dtype]
    ]:
        """Read count fields with load_integers formats and costs.

        Reject negative counts, missing bytes and size overflow with
        out_of_bounds. Zero fields fit at the end. Advance only after
        success. Return owned values without retaining data.
        """
        comptime n = bits // 8
        var room = len(data) - self._offset
        if room < 0 or count < 0 or count > room // n:
            raise EndianError.out_of_bounds
        var end = self._offset + count * n
        var result = load_integers[dtype, order, width, bits=bits](
            data[self._offset : end]
        )
        self._offset = end
        return result^

    def read_payload[
        order: Endian, *, bits: Int = 32
    ](mut self, data: ImmSpan[UInt8, _]) raises EndianError -> ImmSpan[
        UInt8, data.origin
    ]:
        """Read an unsigned byte count and return a view into data in O(1).

        Borrow the complete payload, possibly empty. Missing prefix or
        payload raises out_of_bounds without advancing. The read-only view
        has the input's lifetime and remains valid across cursor movement.
        """
        comptime assert bits in (16, 24, 32, 40, 48, 56, 64)
        var n = load_integer[_Length[bits], order, bits=bits](
            data, self._offset
        )
        var start = self._offset + bits // 8
        if UInt64(n) > UInt64(len(data) - start):
            raise EndianError.out_of_bounds
        self._offset = start + Int(n)
        return data[start : self._offset]

    def read_record[
        T: Movable
    ](
        mut self, decode: Some[def(mut RecordCursor) raises EndianError -> T]
    ) raises EndianError -> T:
        """Decode against a trial cursor, committing only on normal return.

        Empty records may succeed without movement. O(1) time and space
        beyond one callback invocation and moving its result to the caller.
        """
        var trial = self.copy()
        var result = decode(trial)
        self._offset = trial._offset
        return result^

    def write_record(
        mut self,
        data: MutSpan[UInt8, _],
        encode: Some[def(mut RecordWriter) raises EndianError],
    ) raises EndianError:
        """Encode and publish a complete record or leave data and offset intact.

        Reject past-end offsets before invoking encode. Empty records fit
        at the end. On success copy the staged bytes into the original
        storage without resizing or retaining a borrow. For b output bytes
        take O(b+1) time and space beyond the callback's own work.
        """
        var room = len(data) - self._offset
        var writer = RecordWriter(limit=room)
        encode(writer)
        if len(writer) > room:
            raise EndianError.out_of_bounds
        var end = self._offset + len(writer)
        data[self._offset : end].copy_from(Span(writer._bytes))
        self._offset = end
