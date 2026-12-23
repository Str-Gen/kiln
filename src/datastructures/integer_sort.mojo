"""Stable least-significant-digit sorting with 32-bit integer keys."""

from std.collections import ImmSpan, MutSpan
from std.memory import Layout, alloc, bitcast, dealloc
from std.runtime import parallelism_level
from std.runtime._asyncrt import TaskGroup
from std.sys import bit_width_of

comptime _digit_bits = 8
comptime _bins = 1 << _digit_bits
comptime _passes = bit_width_of[UInt32]() // _digit_bits
comptime _Buckets = Array[Int, _bins]
comptime _Histograms = Array[_Buckets, _passes]
comptime _small_limit = 32
# The two-core crossover varied substantially below this size on Intel.
comptime _min_parallel_size = 1 << 19
comptime _min_block_size = 1 << 17


@inline(.always)
def _normalize[
    dtype: DType, width: SIMDLength
](key: SIMD[dtype, width]) -> SIMD[.uint32, width]:
    comptime assert dtype == .uint32 or dtype == .int32
    comptime if dtype == .int32:
        return bitcast[.uint32](key) ^ 0x80000000
    else:
        return bitcast[.uint32](key)


def _offsets(mut counts: _Buckets):
    """Replace counts with exclusive prefixes without allocating a list."""
    var total = 0
    for i in range(_bins):
        var count = counts[i]
        counts[i] = total
        total += count


def _small[
    T: Movable, dtype: DType
](values: MutSpan[T, _], key: Some[def(T) -> Scalar[dtype]]):
    """Stable insertion sort. Evaluate each key before inserting its row."""
    var keys = Array[UInt32, _small_limit](fill=0)
    var ptr = values.unsafe_ptr()
    for i in range(len(values)):
        var k = _normalize(key(values[i]))
        if i == 0 or k >= keys[i - 1]:
            keys[i] = k
            continue
        # SAFETY: Take the live record at i. Each move fills the hole at j
        # from j-1, leaving one hole which we fill before the next iteration.
        var record = ptr.unsafe_offset(i).unsafe_take_pointee()
        var j = i
        while j > 0 and k < keys[j - 1]:
            var previous = ptr.unsafe_offset(j - 1).unsafe_take_pointee()
            ptr.unsafe_offset(j).unsafe_write(previous^)
            keys[j] = keys[j - 1]
            j -= 1
        ptr.unsafe_offset(j).unsafe_write(record^)
        keys[j] = k


@inline(.always)
def _digit[shift: Int](key: UInt32) -> Int:
    return Int((key >> UInt32(shift)) & UInt32(_bins - 1))


@inline(.always)
def _count(mut counts: _Histograms, key: UInt32):
    comptime for p in range(_passes):
        counts[p][_digit[p * _digit_bits](key)] += 1


def _scatter[
    T: Movable, //, shift: Int
](
    source: MutPointer[T, _],
    destination: MutPointer[T, _],
    keys: ImmSpan[UInt32, _],
    next_keys: MutSpan[UInt32, _],
    mut cursor: _Buckets,
):
    _offsets(cursor)
    for i in range(len(keys)):
        var digit = _digit[shift](keys[i])
        var j = cursor[digit]
        cursor[digit] += 1
        comptime if shift < (_passes - 1) * _digit_bits:
            next_keys[j] = keys[i]
        # SAFETY: n live sources and n uninitialized destinations. The
        # disjoint bucket cursors assign each destination exactly once.
        destination.unsafe_offset(j).unsafe_write_move_from(
            source.unsafe_offset(i)
        )


def integer_sort[
    T: Movable, dtype: DType, //
](values: MutSpan[T, _], key: Some[def(T) -> Scalar[dtype]]):
    """Stably reorder records by ascending Int32 or UInt32 key in place.

    Empty and singleton spans are unchanged. Otherwise call the deterministic
    non-raising projection once per record in input order. No borrow escapes.
    Positions may change. O(n+256) work and scratch for fixed-cost operations.
    """
    comptime assert _passes % 2 == 0
    var n = len(values)
    if n < 2:
        return
    if n <= _small_limit:
        _small(values, key)
        return
    var keys = List[UInt32](capacity=n)
    var counts = _Histograms(fill=_Buckets(fill=0))
    var ordered = True
    var previous = UInt32(0)
    for i in range(n):
        var k = _normalize(key(values[i]))
        keys.append(k)
        ordered &= k >= previous
        previous = k
        _count(counts, k)
    if ordered:
        return
    var next_keys = List[UInt32](length=n, fill=0)
    var scratch = alloc(Layout[T](length=n))
    # SAFETY: The first scatter leaves values empty and scratch full.
    # The second reverses ownership. No operation between them raises.
    comptime for pair in range(_passes // 2):
        _scatter[2 * pair * _digit_bits](
            values.unsafe_ptr(),
            scratch.unsafe_ptr(),
            keys,
            next_keys,
            counts[2 * pair],
        )
        _scatter[(2 * pair + 1) * _digit_bits](
            scratch.unsafe_ptr(),
            values.unsafe_ptr(),
            next_keys,
            keys,
            counts[2 * pair + 1],
        )
    dealloc(scratch^)


@inline(.always)
def _place[
    dtype: DType, //, scatter: Bool
](
    value: Scalar[dtype],
    digit: Int,
    dst: MutPointer[Scalar[dtype], _],
    mut cursor: _Buckets,
):
    comptime if scatter:
        # SAFETY: Each block owns disjoint counted slots for every digit.
        dst.unsafe_store(cursor[digit], value)
    cursor[digit] += 1


def _block[
    dtype: DType, //, shift: Int, width: Int, scatter: Bool
](
    src: ImmSpan[Scalar[dtype], _],
    dst: MutPointer[Scalar[dtype], _],
    mut cursor: _Buckets,
):
    """Count or place one source block. Equal digits must advance in order."""
    comptime if not scatter:
        cursor = _Buckets(fill=0)
    var end = len(src) - len(src) % width
    for i in range(0, end, width):
        # SAFETY: Only complete groups, with ordinary element alignment.
        var block = src.unsafe_ptr().unsafe_load[width=width](i)
        var digits = (_normalize(block) >> UInt32(shift)) & UInt32(_bins - 1)
        comptime for lane in range(width):
            _place[scatter](block[lane], Int(digits[lane]), dst, cursor)
    for i in range(end, len(src)):
        _place[scatter](src[i], _digit[shift](_normalize(src[i])), dst, cursor)


__async def _block_task[
    dtype: DType, //, shift: Int, width: Int, scatter: Bool
](
    src: ImmSpan[Scalar[dtype], _],
    dst: MutPointer[Scalar[dtype], _],
    cursor: MutPointer[_Buckets, _],
):
    _block[shift, width, scatter](src, dst, cursor[])


def _stage[
    dtype: DType, //, shift: Int, width: Int, scatter: Bool
](
    src: ImmSpan[Scalar[dtype], _],
    dst: MutPointer[Scalar[dtype], _],
    cursors: MutSpan[_Buckets, _],
):
    """Run one block here, and at most one task per remaining block."""
    var blocks = len(cursors)
    var size = len(src) // blocks
    var group = TaskGroup()
    for b in range(1, blocks):
        var end = len(src) if b == blocks - 1 else (b + 1) * size
        group.create_task(
            _block_task[shift, width, scatter](
                src[b * size : end], dst, Pointer(to=cursors[b])
            )
        )
    _block[shift, width, scatter](src[:size], dst, cursors[0])
    # Each task borrows only for this stage. Join before reusing the table,
    # reading the scattered output or destroying any of the buffers.
    group.wait()


def _parallel_pass[
    dtype: DType, //, shift: Int, width: Int
](
    src: ImmSpan[Scalar[dtype], _],
    dst: MutPointer[Scalar[dtype], _],
    cursors: MutSpan[_Buckets, _],
):
    _stage[shift, width, False](src, dst, cursors)
    # Bucket first, original block second. Equal digits retain input order.
    var total = 0
    for d in range(_bins):
        for b in range(len(cursors)):
            var count = cursors[b][d]
            cursors[b][d] = total
            total += count
    _stage[shift, width, True](src, dst, cursors)


def integer_sort[
    dtype: DType, //, *, width: Int = 1, workers: Int = 1
](values: MutSpan[Scalar[dtype], _]):
    """Stably sort Int32 or UInt32 values in ascending order in place.

    Empty and singleton inputs are unchanged. Positions may change. No
    borrow escapes. Use a power-of-two width and a positive worker budget.
    Small spans run serially. For b active blocks, O(n+256b) work and
    scratch for four byte passes. No parallelism by default.
    """
    comptime assert dtype == .uint32 or dtype == .int32
    comptime assert workers > 0
    comptime assert width > 0 and (width & (width - 1)) == 0
    comptime assert _passes % 2 == 0
    var n = len(values)
    if n < 2:
        return
    if n <= _small_limit:
        _small(values, lambda x -> Scalar[dtype]: x)
        return
    # SAFETY: The first scatter initializes exactly n slots before a
    # subsequent pass reads them. Primitive stores never invoke user code.
    var scratch = List[Scalar[dtype]](unsafe_uninit_length=n)
    comptime if workers > 1:
        var blocks = min(workers, parallelism_level(), n // _min_block_size)
        if n >= _min_parallel_size and blocks > 1:
            var counts = List[_Buckets](length=blocks, fill=_Buckets(fill=0))
            comptime for pair in range(_passes // 2):
                _parallel_pass[2 * pair * _digit_bits, width](
                    values, scratch.unsafe_ptr(), counts
                )
                _parallel_pass[(2 * pair + 1) * _digit_bits, width](
                    scratch, values.unsafe_ptr(), counts
                )
            return
    var counts = _Histograms(fill=_Buckets(fill=0))
    for value in values:
        _count(counts, _normalize(value))
    for p in range(_passes):
        _offsets(counts[p])
    comptime for pair in range(_passes // 2):
        _block[2 * pair * _digit_bits, width, True](
            values, scratch.unsafe_ptr(), counts[2 * pair]
        )
        _block[(2 * pair + 1) * _digit_bits, width, True](
            scratch, values.unsafe_ptr(), counts[2 * pair + 1]
        )
