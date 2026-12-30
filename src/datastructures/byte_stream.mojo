"""Bounded byte devices and prefix-preserving transfers."""
from std.collections import ImmSpan, MutSpan
from std.memory import unsafe_memmove


union ByteStreamError(Equatable, ImplicitlyCopyable, Writable):
    """Checked position, status and progress failures for byte devices."""

    case invalid_seek()
    case invalid_ending()
    case negative_count()
    case overflow()
    case closed()
    case invalid_block()
    case no_line()
    case pending_output()
    case no_progress(Int, Int)


enum SeekOrigin(Equatable, ImplicitlyCopyable, Writable):
    """Position relative to the beginning, current cursor or one past the end.
    """

    case start
    case current
    case end


@fieldwise_init
struct StreamProgress(Equatable, ImplicitlyCopyable, Writable):
    """Input consumed and bytes written per sink in this call."""

    var read: Int
    var written: Int


def _seek(
    offset: Int, origin: SeekOrigin, size: Int, at: Int
) raises ByteStreamError -> Int:
    var base = 0
    if origin == SeekOrigin.current:
        base = at
    elif origin == SeekOrigin.end:
        base = size
    if offset < -base or offset > size - base:
        raise ByteStreamError.invalid_seek()
    return base + offset


def _move(dst: MutSpan[UInt8, _], src: ImmSpan[UInt8, _]) -> Int:
    var n = min(len(dst), len(src))
    if n:
        # SAFETY: n initialized single-byte elements are available
        # on each side. memmove also permits overlapping windows.
        unsafe_memmove(dest=dst.unsafe_ptr(), src=src.unsafe_ptr(), count=n)
    return n


struct ByteSource[o: ImmOrigin](Copyable, Movable):
    """Borrow a fixed byte window. Copies have independent cursors.

    No allocation. O(1) space and constant work except for reading.
    """

    var _data: ImmSpan[UInt8, Self.o]
    var _at: Int

    def __init__(out self, data: ImmSpan[UInt8, Self.o]):
        """Start at the first byte. The span may be empty."""
        self._data = data
        self._at = 0

    def position(self) -> Int:
        """Return the next input index."""
        return self._at

    def remaining(self) -> Int:
        """Return unread length, zero at end."""
        return len(self._data) - self._at

    def seek(
        mut self, offset: Int, origin: SeekOrigin = SeekOrigin.start
    ) raises ByteStreamError:
        """Set a position in [0,size]. Preserve the cursor on failure."""
        self._at = _seek(offset, origin, len(self._data), self._at)

    def read(mut self, dst: MutSpan[UInt8, _]) -> Int:
        """Copy the fitting prefix and advance by its length n in O(n+1)."""
        var n = _move(dst, self._data[self._at :])
        self._at += n
        return n


struct ByteSink[o: MutOrigin](Movable):
    """Borrow fixed mutable storage without growing it.

    No allocation. O(1) space and constant work except for writing.
    """

    var _data: MutSpan[UInt8, Self.o]
    var _at: Int

    def __init__(out self, data: MutSpan[UInt8, Self.o]):
        """Start at the first byte. The span may be empty."""
        self._data = data
        self._at = 0

    def position(self) -> Int:
        """Return the next output index."""
        return self._at

    def remaining(self) -> Int:
        """Return writable length, zero when full."""
        return len(self._data) - self._at

    def seek(
        mut self, offset: Int, origin: SeekOrigin = SeekOrigin.start
    ) raises ByteStreamError:
        """Allow the end position. Invalid offsets leave all bytes unchanged."""
        self._at = _seek(offset, origin, len(self._data), self._at)

    def write(mut self, data: ImmSpan[UInt8, _]) -> Int:
        """Write and advance by the fitting prefix length n in O(n+1)."""
        var n = _move(self._data[self._at :], data)
        self._at += n
        return n


def copy_bytes(
    mut source: ByteSource[_], mut sink: ByteSink[_], *, block: Int = 4096
) raises ByteStreamError -> StreamProgress:
    """Copy the remaining bytes through disjoint windows using O(1) scratch.

    Reject nonpositive blocks first. On a full output report exactly
    the copied prefix. O(n+1) time for n successful bytes.
    """
    if block <= 0:
        raise ByteStreamError.invalid_block()
    var total = 0
    while source.remaining():
        var size = min(block, source.remaining())
        var n = sink.write(source._data[source._at : source._at + size])
        if n == 0:
            raise ByteStreamError.no_progress(total, total)
        source._at += n
        total += n
    return StreamProgress(total, total)


def tee_bytes(
    mut source: ByteSource[_],
    mut first: ByteSink[_],
    mut second: ByteSink[_],
    *,
    block: Int = 4096,
) raises ByteStreamError -> StreamProgress:
    """Copy a common prefix to two disjoint sinks in O(n+1) time.

    All three windows must be disjoint. Check the positive block first.
    Either full sink stops both. Report the progress per sink. O(1) scratch.
    """
    if block <= 0:
        raise ByteStreamError.invalid_block()
    var total = 0
    while source.remaining():
        var n = min(
            block, source.remaining(), first.remaining(), second.remaining()
        )
        if n == 0:
            raise ByteStreamError.no_progress(total, total)
        var chunk = source._data[source._at : source._at + n]
        _ = first.write(chunk)
        _ = second.write(chunk)
        source._at += n
        total += n
    return StreamProgress(total, total)
