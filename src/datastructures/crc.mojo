"""Streaming CRCs and independent fixed-size records. See docs/crc.md."""

from std.bit import bit_reverse
from std.builtin.globals import global_constant
from std.math import iota


trait CRCModel:
    """Parameters in normal polynomial notation with the leading one omitted.

    Use 8 to 64 bits. Polynomial, initial remainder and final XOR must
    fit. Reflection applies independently to each byte and the output.
    """

    comptime bits: Int
    comptime polynomial: UInt64
    comptime initial: UInt64
    comptime final_xor: UInt64
    comptime reflect_input: Bool
    comptime reflect_remainder: Bool


struct CRCSpec[
    width: Int,
    poly: UInt64,
    init: UInt64 = 0,
    xor_out: UInt64 = 0,
    reflect_in: Bool = False,
    reflect_out: Bool = False,
](CRCModel):
    """Define a CRCModel at compile time in Boost.CRC parameter order."""

    comptime bits = Self.width
    comptime polynomial = Self.poly
    comptime initial = Self.init
    comptime final_xor = Self.xor_out
    comptime reflect_input = Self.reflect_in
    comptime reflect_remainder = Self.reflect_out


enum CRCError(Equatable, ImplicitlyCopyable, Writable):
    """A fixed-size record must contain at least one byte."""

    case invalid_record_size


comptime _Word[M: CRCModel] = DType.uint32 if M.bits <= 32 else DType.uint64


def _check[M: CRCModel]():
    comptime assert (
        M.bits >= 8 and M.bits <= 64
    ), "CRC width must be 8 through 64"
    comptime limit = UInt64.max >> UInt64(64 - M.bits)
    comptime assert M.polynomial <= limit, "CRC polynomial does not fit"
    comptime assert M.initial <= limit, "CRC initial remainder does not fit"
    comptime assert M.final_xor <= limit, "CRC final XOR does not fit"


def _table[M: CRCModel]() -> Array[Scalar[_Word[M]], 256]:
    # Evaluated once during compilation. Reflected models keep the whole
    # state reversed, so processing a byte never requires reversing it.
    _check[M]()
    comptime mask = UInt64.max >> UInt64(64 - M.bits)
    var reversed = UInt64(0)
    comptime if M.reflect_input:
        for i in range(M.bits):
            reversed = (reversed << 1) | ((M.polynomial >> UInt64(i)) & 1)
    var result = Array[Scalar[_Word[M]], 256](fill=0)
    for i in range(256):
        var r = UInt64(i)
        comptime if M.reflect_input:
            for _ in range(8):
                r = (r >> 1) ^ (reversed if r & 1 else 0)
        else:
            r <<= UInt64(M.bits - 8)
            for _ in range(8):
                var feedback = r >> UInt64(M.bits - 1)
                r = ((r << 1) & mask) ^ (M.polynomial if feedback else 0)
        result[i] = r.cast[_Word[M]]()
    return result^


struct CRC[M: CRCModel](ImplicitlyCopyable):
    """A copyable, single-word state with a shared constant byte table.

    The first byte is processed immediately, with no trailing augmentation.
    Each stream uses O(1) space in addition to the 256-word table. Copies
    advance independently. CRCs detect accidental transmission errors.
    """

    comptime _dtype = _Word[Self.M]
    comptime _Reg = Scalar[Self._dtype]
    comptime _mask = (UInt64.max >> UInt64(64 - Self.M.bits)).cast[
        Self._dtype
    ]()

    var _state: Self._Reg

    def __init__(out self):
        """Start an empty stream at the model's initial remainder in O(1)."""
        _check[Self.M]()
        self._state = Self._initial()

    @staticmethod
    @inline(.always)
    def _initial() -> Self._Reg:
        comptime if Self.M.reflect_input:
            return (
                bit_reverse(Self.M.initial) >> UInt64(64 - Self.M.bits)
            ).cast[Self._dtype]()
        else:
            return Self.M.initial.cast[Self._dtype]()

    def reset(mut self):
        """Forget all input and restore the initial state in O(1)."""
        self._state = Self._initial()

    def remainder(self) -> UInt64:
        """Read the normal-order remainder before finalization, O(1).

        Returns the initial value on an empty stream. No mutation.
        """
        comptime if Self.M.reflect_input:
            return bit_reverse(UInt64(self._state)) >> UInt64(64 - Self.M.bits)
        else:
            return UInt64(self._state)

    @staticmethod
    @inline(.always)
    def _finish[
        width: Int
    ](r: SIMD[Self._dtype, width]) -> SIMD[.uint64, width]:
        var value = r.cast[DType.uint64]()
        comptime if Self.M.reflect_input != Self.M.reflect_remainder:
            value = bit_reverse(value) >> UInt64(64 - Self.M.bits)
        return value ^ Self.M.final_xor

    def checksum(self) -> UInt64:
        """Read the checksum after optional reflection and final XOR in O(1).

        Finalize the initial remainder for empty input. Further updates
        continue from the same internal state.
        """
        return Self._finish[1](self._state)

    @staticmethod
    @inline(.always)
    def _advance[
        width: Int
    ](state: SIMD[Self._dtype, width], byte: SIMD[.uint8, width]) -> SIMD[
        Self._dtype, width
    ]:
        comptime table = _table[Self.M]()
        ref entries = global_constant[table]()
        var index = byte.cast[Self._dtype]()
        var rest: SIMD[Self._dtype, width]
        comptime if Self.M.reflect_input:
            index ^= state & Self._Reg(255)
            rest = state >> 8
        else:
            index ^= (state >> Self._Reg(Self.M.bits - 8)) & Self._Reg(255)
            rest = (state << 8) & Self._mask
        comptime if width == 1:
            return rest ^ entries[Int(index)]
        else:
            # SAFETY: index is the XOR of two bytes in every lane.
            return rest ^ entries.unsafe_ptr().unsafe_gather[width=width](
                index.cast[DType.int32]()
            )

    def update_byte(mut self, byte: UInt8):
        """Consume one byte in O(1). The caller retains the input."""
        self._state = Self._advance[1](self._state, byte)

    def update(mut self, data: ImmSpan[UInt8, _]):
        """Append n borrowed bytes in O(n+1). Empty input is a no-op."""
        var state = self._state
        for byte in data:
            state = Self._advance[1](state, byte)
        self._state = state

    @staticmethod
    def checksums[
        width: Int = 1
    ](data: ImmSpan[UInt8, _], record_size: Int) raises CRCError -> List[
        UInt64
    ]:
        """Checksum consecutive records, including a final short one.

        A positive record_size is required even on empty input, which
        returns an empty list. Start each record at the initial remainder.
        Borrow data unchanged and return one owned value per record in
        input order. O(n+1) work, O(width) scratch and O(records) output.
        """
        _check[Self.M]()
        comptime assert (
            width > 0 and (width & (width - 1)) == 0
        ), "CRC lane count must be a positive power of two"
        if record_size <= 0:
            raise CRCError.invalid_record_size
        var full = len(data) // record_size
        var count = full + Int(len(data) % record_size != 0)
        var result = List[UInt64](length=count, fill=0)
        var record = 0
        comptime if width > 1:
            if full >= width:
                var offsets = iota[DType.int, width]() * record_size
                var src = data.unsafe_ptr()
                var dst = result.unsafe_ptr()
                while record <= full - width:
                    var state = SIMD[Self._dtype, width](Self._initial())
                    for j in range(record_size):
                        # SAFETY: (record+lane)*record_size+j < len(data).
                        # At least width complete records exist, so even the
                        # largest lane offset fits Int. Each load is a byte.
                        var b = src.unsafe_gather[width=width](
                            offsets + (record * record_size + j)
                        )
                        state = Self._advance[width](state, b)
                    # SAFETY: record+width <= full <= count. The list
                    # holds initialized UInt64 elements, scalar aligned.
                    dst.unsafe_store[width=width](
                        record, Self._finish[width](state)
                    )
                    record += width
        for i in range(record, count):
            var start = i * record_size
            var end = start + min(record_size, len(data) - start)
            var crc = Self()
            crc.update(data[start:end])
            result[i] = crc.checksum()
        return result^


comptime CRC32 = CRC[
    CRCSpec[32, 0x04C11DB7, 0xFFFFFFFF, 0xFFFFFFFF, True, True]
]
comptime CRC32C = CRC[
    CRCSpec[32, 0x1EDC6F41, 0xFFFFFFFF, 0xFFFFFFFF, True, True]
]
comptime CRC64ECMA = CRC[CRCSpec[64, 0x42F0E1EBA9EA3693]]
