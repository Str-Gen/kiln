"""Check stream and batch CRCs against bitwise polynomial division."""

from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    CRC,
    CRCModel,
    CRCSpec,
    CRCError,
    CRC32,
    CRC32C,
    CRC64ECMA,
)


struct _UnequalReflections(CRCModel):
    comptime bits = 13
    comptime polynomial = UInt64(0x1CF5)
    comptime initial = UInt64(0x159A)
    comptime final_xor = UInt64(0x11B)
    comptime reflect_input = True
    comptime reflect_remainder = False


def _reverse(x: UInt64, length: Int) -> UInt64:
    var result = UInt64(0)
    for i in range(length):
        result = (result << 1) | ((x >> UInt64(i)) & 1)
    return result


def _advance[M: CRCModel](var state: UInt64, byte: UInt8) -> UInt64:
    for bit in range(8):
        var pos = bit if M.reflect_input else 7 - bit
        var incoming = (UInt64(byte) >> UInt64(pos)) & 1
        var feedback = incoming ^ (state >> UInt64(M.bits - 1))
        state = (state << 1) & (UInt64.max >> UInt64(64 - M.bits))
        if feedback != 0:
            state ^= M.polynomial
    return state


def _finish[M: CRCModel](state: UInt64) -> UInt64:
    var r = _reverse(state, M.bits) if M.reflect_remainder else state
    return r ^ M.final_xor


def _prefixes[M: CRCModel](data: ImmSpan[UInt8, _]) raises:
    var running = CRC[M]()
    var state = M.initial
    for i in range(len(data) + 1):
        assert_equal(running.remainder(), state)
        assert_equal(running.checksum(), _finish[M](state))
        assert_equal(running.checksum(), _finish[M](state))
        var joined = running.copy()
        joined.update(data[i:])
        var whole = CRC[M]()
        whole.update(data)
        assert_equal(joined.checksum(), whole.checksum())
        if i < len(data):
            running.update_byte(data[i])
            state = _advance[M](state, data[i])
    running.reset()
    assert_equal(running.remainder(), M.initial)
    assert_equal(running.checksum(), _finish[M](M.initial))


def test_standard_vectors() raises:
    var text = String("123456789")
    var bytes = text.as_bytes()
    var ieee = CRC32()
    assert_equal(ieee.checksum(), UInt64(0))
    ieee.update(bytes)
    assert_equal(ieee.checksum(), UInt64(0xCBF43926))
    var castagnoli = CRC32C()
    castagnoli.update(bytes)
    assert_equal(castagnoli.checksum(), UInt64(0xE3069283))
    var ecma = CRC64ECMA()
    ecma.update(bytes)
    assert_equal(ecma.checksum(), UInt64(0x6C40DF5F0B497347))
    var ccitt = CRC[CRCSpec[16, 0x1021, 0xFFFF]]()
    ccitt.update(bytes)
    assert_equal(ccitt.checksum(), UInt64(0x29B1))
    var arc = CRC[CRCSpec[16, 0x8005, 0, 0, True, True]]()
    arc.update(bytes)
    assert_equal(arc.checksum(), UInt64(0xBB3D))
    var smbus = CRC[CRCSpec[8, 7]]()
    smbus.update(bytes)
    assert_equal(smbus.checksum(), UInt64(0xF4))


def test_all_bytes_and_splits() raises:
    var data = List[UInt8]()
    for i in range(256):
        data.append(UInt8(i))
    _prefixes[CRCSpec[8, 7]](data)
    _prefixes[_UnequalReflections](data)
    _prefixes[CRCSpec[16, 0x1021, 123, 17, False, True]](data)
    _prefixes[CRCSpec[32, 0x04C11DB7, 0xFFFFFFFF, 0xFFFFFFFF, True, True]](data)
    _prefixes[CRCSpec[40, 0x0004820009, 0xA010000100, 0x67240]](data)
    _prefixes[CRCSpec[64, 0x42F0E1EBA9EA3693]](data)
    _prefixes[CRCSpec[64, 0x42F0E1EBA9EA3693, UInt64.max, 0, True, True]](data)


def _records[M: CRCModel, width: Int](data: ImmSpan[UInt8, _]) raises:
    for size in [1, 2, 3, 7, 15, 17, 63, 128, 4096, Int.max]:
        for count in [
            0,
            1,
            width - 1,
            width,
            width + 1,
            127,
            128,
            129,
            len(data),
        ]:
            var chunk = data[:count]
            var actual = CRC[M].checksums[width](chunk, size)
            var one = CRC[M].checksums[1](chunk, size)
            assert_equal(actual, one)
            var pos = 0
            var k = 0
            while pos < count:
                var state = M.initial
                var end = pos + min(size, count - pos)
                while pos < end:
                    state = _advance[M](state, chunk[pos])
                    pos += 1
                assert_equal(actual[k], _finish[M](state))
                k += 1
            assert_equal(len(actual), k)


def test_offset_records_and_lane_tails() raises:
    var data = List[UInt8]()
    var state = UInt64(20261223)
    for _ in range(1031):
        state = state * 6364136223846793005 + 1442695040888963407
        data.append(UInt8(state >> 56))
    var bytes = data[1 : len(data) - 1]
    comptime for width in [1, 2, 4, 8, 16]:
        _records[CRCSpec[8, 7], width](bytes)
        _records[_UnequalReflections, width](bytes)
        _records[
            CRCSpec[32, 0x04C11DB7, 0xFFFFFFFF, 0xFFFFFFFF, True, True], width
        ](bytes)
        _records[CRCSpec[64, 0x42F0E1EBA9EA3693], width](bytes)
    _records[CRCSpec[40, 0x0004820009], simd_width_of[UInt64]()](bytes)
    _records[CRCSpec[16, 0x1021, 7, 99, False, True], simd_width_of[UInt32]()](
        bytes
    )


def test_invalid_record_size() raises:
    var empty = List[UInt8]()
    with assert_raises(error=CRCError.invalid_record_size):
        _ = CRC32.checksums[4](empty, 0)
    with assert_raises(error=CRCError.invalid_record_size):
        _ = CRC64ECMA.checksums(empty, -1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
