"""Transactional typed records over checked byte fields. See docs/archive.md."""
from std.builtin.rebind import downcast, rebind_var
from std.collections import ImmSpan
from std.sys import Endian, bit_width_of, size_of
from std.utils.variant import Variant
from .endian import _load_field, _store_field
from .records import RecordWriter, RecordCursor


enum ArchiveError(Equatable, ImplicitlyCopyable, Writable):
    """Malformed data, incorrect policy or insufficient resource limits."""

    case invalid_limit
    case output_limit
    case payload_limit
    case item_limit
    case truncated
    case trailing_bytes
    case type_mismatch
    case version_mismatch
    case invalid_tag
    case invalid_value
    case invalid_codec
    case size_overflow


trait ArchiveCodec:
    """Encode and decode one owned value with a known minimum byte size.

    Compose writer.put and reader.get in the same order. Keep min_size
    positive. Do not replace the supplied writer or reader. Propagate
    failures to roll back the enclosing operation.
    """

    comptime Value: Movable & Deinitable
    comptime min_size: Int

    @staticmethod
    def write(mut writer: ArchiveWriter, value: Self.Value) raises ArchiveError:
        ...

    @staticmethod
    def read(mut reader: ArchiveReader[_]) raises ArchiveError -> Self.Value:
        ...


struct ArchiveWriter(Movable, Sized):
    """Grow an owned archive up to a byte limit. Each put is atomic."""

    var _stage: RecordWriter

    def __init__(out self, *, limit: Int = Int.max) raises ArchiveError:
        """Create empty staging. Reject a negative limit."""
        try:
            self._stage = RecordWriter(limit=limit)
        except:
            raise ArchiveError.invalid_limit

    def __len__(self) -> Int:
        """Return the number of encoded bytes."""
        return len(self._stage)

    def bytes(self) -> ImmSpan[UInt8, origin_of(self._stage._bytes[0])]:
        """Borrow all encoded bytes until the next mutation, move or drop."""
        return self._stage._bytes[:]

    def finish(deinit self) -> List[UInt8]:
        """Transfer all bytes into an owned list without copying."""
        var result = List[UInt8]()
        swap(result, self._stage._bytes)
        return result^

    def put[C: ArchiveCodec](mut self, value: C.Value) raises ArchiveError:
        """Append one value. Discard newly staged bytes on failure.

        Borrow the input for this call. No retained references.
        Space may remain reserved after a failing write.
        """
        comptime assert C.min_size > 0, "invalid archive minimum size"
        var start = len(self)
        if C.min_size > self._stage._limit - start:
            raise ArchiveError.output_limit
        try:
            C.write(self, value)
            if len(self) - start < C.min_size:
                raise ArchiveError.invalid_codec
        except e:
            self._stage._bytes.shrink(start)
            raise e


struct ArchiveReader[o: ImmOrigin](Copyable, Movable):
    """Borrow immutable bytes and track a position and nested item budget.

    Copies share the input and advance independently. A failed get
    keeps both the position and the remaining budget.
    """

    var _data: ImmSpan[UInt8, Self.o]
    var _cursor: RecordCursor
    var _items: Int
    var _max_payload: Int

    def __init__(
        out self,
        data: ImmSpan[UInt8, Self.o],
        *,
        max_items: Int = 65536,
        max_payload: Int = 67108864,
    ) raises ArchiveError:
        """Set a total item limit and a byte limit per record payload."""
        if max_items < 0 or max_payload < 0:
            raise ArchiveError.invalid_limit
        self._data = data
        self._cursor = RecordCursor()
        self._items = max_items
        self._max_payload = max_payload

    def position(self) -> Int:
        """Return the next byte index relative to this reader."""
        return self._cursor.position()

    def remaining(self) -> Int:
        """Return the number of bytes still available."""
        return len(self._data) - self.position()

    def items_left(self) -> Int:
        """Return the aggregate budget left for counted elements."""
        return self._items

    def get[C: ArchiveCodec](mut self) raises ArchiveError -> C.Value:
        """Read one owned value, committing its cursor and budget together."""
        comptime assert C.min_size > 0, "invalid archive minimum size"
        if self.remaining() < C.min_size:
            raise ArchiveError.truncated
        var trial = self.copy()
        var value = C.read(trial)
        if trial.position() - self.position() < C.min_size:
            raise ArchiveError.invalid_codec
        self._cursor = trial._cursor.copy()
        self._items = trial._items
        return value^

    def _count[C: ArchiveCodec](mut self) raises ArchiveError -> Int:
        comptime assert C.min_size > 0, "invalid archive minimum size"
        var count = Int(self.get[ArchiveScalar[.uint32]]())
        if count > self._items:
            raise ArchiveError.item_limit
        if count > self.remaining() // C.min_size:
            raise ArchiveError.truncated
        if count > Int.max // max(1, size_of[C.Value]()):
            raise ArchiveError.size_overflow
        self._items -= count
        return count


struct ArchiveScalar[d: DType, order: Endian = Endian.little](ArchiveCodec):
    """Binary signed or unsigned 8/16/32/64-bit fields, Float32 and Float64.

    Preserve all bits, including signed zeros and NaN payloads. O(1)
    decoding and amortized O(1) writing. Default to little endian.
    """

    comptime Value = Scalar[Self.d]
    comptime min_size = bit_width_of[Self.d]() // 8

    comptime _supported = Self.d in (
        DType.int8,
        DType.uint8,
        DType.int16,
        DType.uint16,
        DType.int32,
        DType.uint32,
        DType.int64,
        DType.uint64,
        DType.float32,
        DType.float64,
    )

    @staticmethod
    def write(mut writer: ArchiveWriter, value: Self.Value) raises ArchiveError:
        """Append the exact scalar bit pattern."""
        comptime assert Self._supported, "unsupported archive scalar"
        var start = len(writer)
        if Self.min_size > writer._stage._limit - start:
            raise ArchiveError.output_limit
        # SAFETY: the field is fixed width and the nonraising store
        # initializes every new byte before any reader can see it.
        writer._stage._bytes.resize(unsafe_uninit_length=start + Self.min_size)
        _store_field[Self.d, Self.order, Self.min_size * 8](
            writer._stage._bytes, value, start
        )

    @staticmethod
    def read(mut reader: ArchiveReader[_]) raises ArchiveError -> Self.Value:
        """Decode one complete scalar."""
        comptime assert Self._supported, "unsupported archive scalar"
        if reader.remaining() < Self.min_size:
            raise ArchiveError.truncated
        var at = reader.position()
        reader._cursor._offset += Self.min_size
        return _load_field[Self.d, Self.order, Self.min_size * 8](
            reader._data, at
        )


comptime _Count = ArchiveScalar[.uint32]


struct ArchiveRecord[Body: ArchiveCodec, tag: Int, version: Int = 1](
    ArchiveCodec
):
    """Frame a body by type, version and exact body length in bytes.

    Metadata is little endian and occupies 10 bytes. The body codec
    determines its own layout. O(1) overhead beyond the body.
    """

    comptime Value = Self.Body.Value
    comptime min_size = 10 + Self.Body.min_size

    @staticmethod
    def _check():
        comptime assert (
            0 <= Self.tag <= 0xFFFFFFFF
        ), "archive type tag out of range"
        comptime assert (
            0 <= Self.version <= 65535
        ), "archive version out of range"

    @staticmethod
    def write(mut writer: ArchiveWriter, value: Self.Value) raises ArchiveError:
        """Reserve the header, then backfill the checked byte count."""
        Self._check()
        writer.put[_Count](UInt32(Self.tag))
        writer.put[ArchiveScalar[.uint16]](UInt16(Self.version))
        var mark = len(writer)
        writer.put[_Count](0)
        writer.put[Self.Body](value)
        var size = len(writer) - mark - 4
        if size > 0xFFFFFFFF:
            raise ArchiveError.size_overflow
        _store_field[.uint32, Endian.little, 32](
            writer._stage._bytes, UInt32(size), mark
        )

    @staticmethod
    def read(mut reader: ArchiveReader[_]) raises ArchiveError -> Self.Value:
        """Validate metadata and isolate the body in a bounded subreader."""
        Self._check()
        if reader.get[_Count]() != UInt32(Self.tag):
            raise ArchiveError.type_mismatch
        if reader.get[ArchiveScalar[.uint16]]() != UInt16(Self.version):
            raise ArchiveError.version_mismatch
        var size = Int(reader.get[_Count]())
        if size > reader._max_payload:
            raise ArchiveError.payload_limit
        if size > reader.remaining():
            raise ArchiveError.truncated
        var start = reader.position()
        var body = ArchiveReader(
            reader._data[start : start + size],
            max_items=reader._items,
            max_payload=reader._max_payload,
        )
        var result = body.get[Self.Body]()
        if body.remaining():
            raise ArchiveError.trailing_bytes
        reader._cursor._offset += size
        reader._items = body._items
        return result^


def _write_count(mut writer: ArchiveWriter, n: Int) raises ArchiveError:
    if n > 0xFFFFFFFF:
        raise ArchiveError.size_overflow
    writer.put[_Count](UInt32(n))


struct ArchiveSequence[Item: ArchiveCodec](ArchiveCodec):
    """List of independently encoded items after a little-endian UInt32 count.

    Read and write in input order. Linear work plus element costs.
    Check the total element budget and minimum bytes before allocating.
    """

    comptime Value = List[Self.Item.Value]
    comptime min_size = 4

    @staticmethod
    def write(mut writer: ArchiveWriter, value: Self.Value) raises ArchiveError:
        """Borrow the list and each element in turn."""
        comptime assert Self.Item.min_size > 0, "invalid archive minimum size"
        _write_count(writer, len(value))
        var room = writer._stage._limit - len(writer)
        if len(value) > room // Self.Item.min_size:
            raise ArchiveError.output_limit
        # Reserve at least the minimum body once. Retain geometric
        # growth when a sequence contains many short sequences.
        var minimum = len(writer) + len(value) * Self.Item.min_size
        var capacity = writer._stage._bytes.capacity()
        if minimum > capacity:
            var growth = min(capacity, writer._stage._limit - capacity)
            writer._stage._bytes.reserve(max(minimum, capacity + growth))
        for i in range(len(value)):
            writer.put[Self.Item](value[i])

    @staticmethod
    def read(mut reader: ArchiveReader[_]) raises ArchiveError -> Self.Value:
        """Build a list, dropping the decoded prefix on failure."""
        var n = reader._count[Self.Item]()
        var result = Self.Value(capacity=n)
        for _ in range(n):
            result.append(reader.get[Self.Item]())
        return result^


struct ArchiveIntegers[d: DType, order: Endian = Endian.little, width: Int = 1](
    ArchiveCodec
):
    """Bulk implementation of a sequence of 16/32/64-bit integer fields.

    Use the record batch kernels and a scalar tail. O(n+1) time.
    """

    comptime Value = List[Scalar[Self.d]]
    comptime min_size = 4

    @staticmethod
    def write(mut writer: ArchiveWriter, value: Self.Value) raises ArchiveError:
        """Append the count and packed fields."""
        _write_count(writer, len(value))
        try:
            writer._stage.write_many[Self.d, Self.order, Self.width](value)
        except:
            raise ArchiveError.output_limit

    @staticmethod
    def read(mut reader: ArchiveReader[_]) raises ArchiveError -> Self.Value:
        """Check the count, then decode a batch into owned memory."""
        var n = reader._count[ArchiveScalar[Self.d, Self.order]]()
        try:
            return reader._cursor.read_many[Self.d, Self.order, Self.width](
                reader._data, n
            )
        except:
            raise ArchiveError.truncated


struct ArchiveOptional[Item: ArchiveCodec](ArchiveCodec):
    """A byte tag and at most one item. O(1) overhead beyond the item."""

    comptime Value = Optional[Self.Item.Value]
    comptime min_size = 1

    @staticmethod
    def write(mut writer: ArchiveWriter, value: Self.Value) raises ArchiveError:
        """Append zero for absent or one and a present value."""
        if value:
            writer.put[ArchiveScalar[.uint8]](1)
            writer.put[Self.Item](value.value())
        else:
            writer.put[ArchiveScalar[.uint8]](0)

    @staticmethod
    def read(mut reader: ArchiveReader[_]) raises ArchiveError -> Self.Value:
        """Reject every tag except zero and one."""
        var tag = reader.get[ArchiveScalar[.uint8]]()
        if tag == 0:
            return None
        if tag != 1:
            raise ArchiveError.invalid_tag
        return Self.Value(reader.get[Self.Item]())


struct ArchivePair[First: ArchiveCodec, Second: ArchiveCodec](ArchiveCodec):
    """Two owned fields, in order without a count or padding.

    The minimum size and work are additive. Use put/get to commit both
    fields together, including the item budgets of any nested sequences.
    """

    comptime Value = Tuple[Self.First.Value, Self.Second.Value]
    comptime min_size = Self.First.min_size + Self.Second.min_size

    @staticmethod
    def write(mut writer: ArchiveWriter, value: Self.Value) raises ArchiveError:
        """Borrow both fields and append their encodings in tuple order."""
        writer.put[Self.First](value[0])
        writer.put[Self.Second](value[1])

    @staticmethod
    def read(mut reader: ArchiveReader[_]) raises ArchiveError -> Self.Value:
        """Own both fields. An incomplete second field drops the first."""
        var first = reader.get[Self.First]()
        var second = reader.get[Self.Second]()
        return (first^, second^)


comptime _Value[C: ArchiveCodec]: Movable & Deinitable = C.Value
comptime _Slot[C: ArchiveCodec]: Movable & Deinitable & Defaultable = Optional[
    C.Value
]


def _tuple_min[*Fields: ArchiveCodec]() -> Int:
    var n = 0
    comptime for i in range(Fields.length):
        comptime assert Fields[i].min_size > 0, "invalid field minimum"
        if Fields[i].min_size > Int.max - n:
            return 0
        n += Fields[i].min_size
    return n


struct ArchiveTuple[*Fields: ArchiveCodec](ArchiveCodec):
    """A nonempty tuple with one untagged value per codec, in order.

    Work is linear in arity plus codec costs. The reader temporarily
    owns one typed slot per field. Use put/get for atomic rollback.
    """

    comptime Value = Tuple[*Self.Fields.Map[_Value]()]
    comptime min_size = _tuple_min[*Self.Fields]()

    @staticmethod
    def write(mut writer: ArchiveWriter, value: Self.Value) raises ArchiveError:
        """Borrow and write each field once, from left to right."""
        comptime for i in range(Self.Fields.length):
            # Map preserves index i. Refine its projected associated type.
            ref v = rebind[Self.Fields[i].Value](value[i])
            writer.put[Self.Fields[i]](v)

    @staticmethod
    def read(mut reader: ArchiveReader[_]) raises ArchiveError -> Self.Value:
        """Stage fields in order. On failure each filled slot owns its cleanup.
        """
        var slots = Tuple[*Self.Fields.Map[_Slot]()]()
        comptime for i in range(Self.Fields.length):
            ref slot = rebind[Optional[Self.Fields[i].Value]](slots[i])
            slot = reader.get[Self.Fields[i]]()

        def take[i: Int]() {mut slots} -> Self.Value.Ts[i]:
            ref cell = rebind[Optional[Self.Value.Ts[i]]](slots[i])
            return cell.take()

        return Self.Value(init_with=take)


def _variant_min[*Options: ArchiveCodec]() -> Int:
    comptime assert 2 <= Options.length <= 256, "expected 2 to 256 alternatives"
    var n = Int.max
    comptime for i in range(Options.length):
        comptime assert Options[i].min_size > 0, "invalid alternative minimum"
        comptime for j in range(i):
            comptime assert (
                Options[i].Value != Options[j].Value
            ), "archive alternatives must have distinct types"
        n = min(n, Options[i].min_size)
    return 1 + n if n < Int.max else 0


struct ArchiveVariant[*Options: ArchiveCodec](ArchiveCodec):
    """One zero-based byte tag followed by a selected payload.

    Use 2 through 256 distinct Value types in wire order. Allow linear
    dispatch plus the active codec cost and space for one payload.
    """

    comptime Value = Variant[*Self.Options.Map[_Value]()]
    comptime min_size = _variant_min[*Self.Options]()

    @staticmethod
    def write(mut writer: ArchiveWriter, value: Self.Value) raises ArchiveError:
        """Borrow the active field. Use put for atomic tag and payload."""
        comptime for i in range(Self.Options.length):
            comptime C = Self.Options[i]
            comptime T = C.Value
            if value.isa[T]():
                writer.put[ArchiveScalar[.uint8]](UInt8(i))
                # SAFETY: isa verified the exact type and value is immutable.
                writer.put[C](value.unsafe_get[T]())
                return
        raise ArchiveError.invalid_tag

    @staticmethod
    def read(mut reader: ArchiveReader[_]) raises ArchiveError -> Self.Value:
        """Own one decoded alternative or reject an unknown tag after preflight.
        """
        var tag = reader.get[ArchiveScalar[.uint8]]()
        comptime for i in range(Self.Options.length):
            if tag == UInt8(i):
                return Self.Value(reader.get[Self.Options[i]]())
        raise ArchiveError.invalid_tag


struct ArchiveTable[Key: ArchiveCodec, Item: ArchiveCodec](ArchiveCodec):
    """Count followed by key/value rows in the borrowed Dict's iteration order.

    Require copyable fields and hashable, equatable keys. One item per
    row, plus nested counts. Use put/get to commit the whole table.
    """

    comptime _K = downcast[
        Self.Key.Value, Copyable & Deinitable & Hashable & Equatable
    ]
    comptime _V = downcast[Self.Item.Value, Copyable & Deinitable]
    comptime Value = Dict[Self._K, Self._V]
    comptime min_size = 4

    @staticmethod
    def write(mut writer: ArchiveWriter, value: Self.Value) raises ArchiveError:
        """Scan entries once plus field costs. An empty table writes four zeros.
        """
        _write_count(writer, len(value))
        for row in value.items():
            writer.put[Self.Key](rebind[Self.Key.Value](row.key))
            writer.put[Self.Item](rebind[Self.Item.Value](row.value))

    @staticmethod
    def read(mut reader: ArchiveReader[_]) raises ArchiveError -> Self.Value:
        """Read an owned Dict. Reject a duplicate before its second value.

        O(n) expected and O(n²) worst-case table work plus field costs,
        O(n) entries. Grow only as entries successfully decode.
        """
        var n = reader._count[ArchivePair[Self.Key, Self.Item]]()
        var data = Self.Value()
        for _ in range(n):
            var key = rebind_var[Self._K](reader.get[Self.Key]())
            if key in data:
                raise ArchiveError.invalid_value
            data[key^] = rebind_var[Self._V](reader.get[Self.Item]())
        return data^
