"""Packed Haar transforms. See docs/haar.md."""

from std.collections import Array, ImmSpan, MutSpan
from std.math import isfinite, abs, copysign


enum HaarError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid samples, coefficients or out-of-range transforms."""

    case nonfinite
    case overflow
    case level
    case threshold


comptime _H = Float64(0.707106781186547524400844362104849)


def _deinterleave[w: Int, parity: Int]() -> Array[SIMDLength, w]:
    var mask = Array[SIMDLength, w](fill=0)
    for i in range(w):
        mask[i] = 2 * i + parity
    return mask^


@inline(.always)
def _pair[
    w: Int
](a: SIMD[.float64, w], b: SIMD[.float64, w]) raises HaarError -> Tuple[
    SIMD[.float64, w], SIMD[.float64, w]
]:
    var low = (a + b) * _H
    var high = (a - b) * _H
    if not (isfinite(low) & isfinite(high)).reduce_and():
        # A sum may overflow before normalization. Halve only affected
        # pairs and keep small results in other lanes unchanged.
        low = isfinite(low).select(low, (a * 0.5 + b * 0.5) * (2 * _H))
        high = isfinite(high).select(high, (a * 0.5 - b * 0.5) * (2 * _H))
        # Report the first failing pair for every SIMD width.
        for j in range(w):
            if not isfinite(a[j]) or not isfinite(b[j]):
                raise HaarError.nonfinite
            if not isfinite(low[j]) or not isfinite(high[j]):
                raise HaarError.overflow
    return low, high


def _carry(x: Float64) raises HaarError -> Float64:
    if not isfinite(x):
        raise HaarError.nonfinite
    return x


def _analyze[
    w: Int
](src: ImmSpan[Float64, _], dst: MutSpan[Float64, _]) raises HaarError:
    comptime assert w in (1, 2, 4, 8, 16), "invalid Haar width"
    var pairs = len(src) // 2
    var split = len(src) - pairs
    var i = 0
    comptime if w > 1:
        while pairs - i >= w:
            # The two registers cover exactly w input pairs. The output
            # bands have at least pairs slots each in a disjoint buffer.
            var a = src.unsafe_ptr().unsafe_load[width=w](2 * i)
            var b = src.unsafe_ptr().unsafe_load[width=w](2 * i + w)
            var (low, high) = _pair[w](
                a.shuffle[mask=_deinterleave[w, 0]()](b),
                a.shuffle[mask=_deinterleave[w, 1]()](b),
            )
            dst.unsafe_ptr().unsafe_store(i, low)
            dst.unsafe_ptr().unsafe_store(split + i, high)
            i += w
    while i < pairs:
        var (low, high) = _pair[1](src[2 * i], src[2 * i + 1])
        dst[i] = low
        dst[split + i] = high
        i += 1
    if split > pairs:
        dst[pairs] = _carry(src[2 * pairs])


def haar_analysis[
    width: Int = 4
](samples: ImmSpan[Float64, _]) raises HaarError -> List[Float64]:
    """Own ceil(n/2) low values then floor(n/2) details. O(n+1) time and space.

    Borrow finite samples. Carry an odd last sample unchanged. Empty
    gives empty. Reject nonfinite input or an overflowing result.
    Choose width 1, 2, 4, 8 or 16.
    """
    var result = List[Float64](length=len(samples), fill=0)
    _analyze[width](samples, MutSpan(result))
    return result^


def _interleave[w: Int, block: Int]() -> Array[SIMDLength, w]:
    var mask = Array[SIMDLength, w](fill=0)
    for i in range(w):
        var j = block * w + i
        mask[i] = j // 2 + w * (j % 2)
    return mask^


@inline(.always)
def _filter[
    w: Int, enabled: Bool, soft: Bool
](x: SIMD[.float64, w], cutoff: Float64) -> SIMD[.float64, w]:
    comptime if not enabled:
        return x
    else:
        comptime V = SIMD[.float64, w]
        var a = abs(x)
        comptime if soft:
            return copysign(max(V(0), a - V(cutoff)), x)
        else:
            return a.gt(V(cutoff)).select(x, V(0))


def _synthesize[
    w: Int, filter: Bool = False, soft: Bool = False
](
    lows: ImmSpan[Float64, _],
    details: ImmSpan[Float64, _],
    dst: MutSpan[Float64, _],
    cutoff: Float64 = 0,
) raises HaarError:
    comptime assert w in (1, 2, 4, 8, 16), "invalid Haar width"
    var pairs = len(details)
    var split = len(lows)
    var i = 0
    comptime if w > 1:
        while pairs - i >= w:
            # One complete group in each band gives two full registers
            # of output in a separate buffer of the same length.
            var low = lows.unsafe_ptr().unsafe_load[width=w](i)
            var high = details.unsafe_ptr().unsafe_load[width=w](i)
            var (a, b) = _pair[w](low, _filter[w, filter, soft](high, cutoff))
            dst.unsafe_ptr().unsafe_store(
                2 * i, a.shuffle[mask=_interleave[w, 0]()](b)
            )
            dst.unsafe_ptr().unsafe_store(
                2 * i + w, a.shuffle[mask=_interleave[w, 1]()](b)
            )
            i += w
    while i < pairs:
        var (a, b) = _pair[1](
            lows[i], _filter[1, filter, soft](details[i], cutoff)
        )
        dst[2 * i] = a
        dst[2 * i + 1] = b
        i += 1
    if split > pairs:
        dst[2 * pairs] = _carry(lows[pairs])


def haar_synthesis[
    width: Int = 4
](bands: ImmSpan[Float64, _]) raises HaarError -> List[Float64]:
    """Recover n samples from low and detail bands in O(n+1) time and space.

    Borrow finite coefficients and own the new result. The unmatched
    low value becomes the last sample. Empty gives empty. Use the same
    widths and error behavior as haar_analysis.
    """
    var result = List[Float64](length=len(bands), fill=0)
    var split = len(bands) - len(bands) // 2
    _synthesize[width](bands[:split], bands[split:], MutSpan(result))
    return result^


def _prefix(n: Int, level: Int) -> Int:
    return 0 if n == 0 else 1 + ((n - 1) >> level)


struct HaarPyramid[width: Int = 4](Copyable, Movable, Sized):
    """Own a sequence of nested low-band transforms. Copies are independent."""

    var _data: List[Float64]
    var _levels: Int

    def __init__(
        out self, samples: ImmSpan[Float64, _], levels: Int = -1
    ) raises HaarError:
        """Analyze a borrowed signal in O(n+1) time and space.

        Choose -1 for all levels or 0 through ceil(log2(n)) for n>1.
        Empty and singleton permit depth zero. Reject other depths and
        apply haar_analysis checks at each stage, including finite input
        at depth zero.
        """
        comptime assert Self.width in (1, 2, 4, 8, 16), "invalid Haar width"
        var n = len(samples)
        var depth = 0
        var live = n
        while live > 1:
            live -= live // 2
            depth += 1
        if levels < -1 or levels > depth:
            raise HaarError.level
        var count = depth if levels == -1 else levels
        var data = List[Float64](length=n, fill=0)
        if count == 0:
            for i in range(n):
                data[i] = _carry(samples[i])
        else:
            _analyze[Self.width](samples, MutSpan(data))
            if count > 1:
                var scratch = List[Float64](length=_prefix(n, 1), fill=0)
                for k in range(1, count):
                    var size = _prefix(n, k)
                    _analyze[Self.width](data[:size], MutSpan(scratch)[:size])
                    MutSpan(data)[:size].copy_from(scratch[:size])
        self._data = data^
        self._levels = count

    def __len__(self) -> Int:
        """Return the input and coefficient count in O(1)."""
        return len(self._data)

    def levels(self) -> Int:
        """Return the number of transformed bands in O(1)."""
        return self._levels

    def coefficients(self) -> ImmSpan[Float64, origin_of(self._data[0])]:
        """Borrow all coefficients in O(1) while the owner stays alive."""
        return ImmSpan(self._data)

    def approximation(self) -> ImmSpan[Float64, origin_of(self._data[0])]:
        """Borrow the residual low band in O(1), empty for empty input."""
        return self.coefficients()[: _prefix(len(self), self._levels)]

    def detail(
        self, level: Int
    ) raises HaarError -> ImmSpan[Float64, origin_of(self._data[0])]:
        """Borrow detail 1 (finest) through levels(), else raise level. O(1)."""
        if level < 1 or level > self._levels:
            raise HaarError.level
        return self.coefficients()[
            _prefix(len(self), level) : _prefix(len(self), level - 1)
        ]

    def _restore[
        filter: Bool, soft: Bool
    ](self, cutoff: Float64) raises HaarError -> List[Float64]:
        if self._levels == 0:
            return self._data.copy()
        var n = len(self)
        var data = List[Float64](length=n, fill=0)
        if self._levels == 1:
            _synthesize[Self.width, filter, soft](
                self.approximation(), self.detail(1), MutSpan(data), cutoff
            )
            return data^
        var half = List[Float64](length=_prefix(n, 1), fill=0)
        var length = _prefix(n, self._levels)
        # Each step produces the low band for the next. Odd levels
        # write the full-size buffer, so level one finishes there.
        if self._levels % 2:
            MutSpan(half)[:length].copy_from(self.approximation())
        else:
            MutSpan(data)[:length].copy_from(self.approximation())
        for level in range(self._levels, 0, -1):
            var details = self.detail(level)
            var size = length + len(details)
            if level % 2:
                _synthesize[Self.width, filter, soft](
                    half[:length], details, MutSpan(data)[:size], cutoff
                )
            else:
                _synthesize[Self.width, filter, soft](
                    data[:length], details, MutSpan(half)[:size], cutoff
                )
            length = size
        return data^

    def reconstruct(self) raises HaarError -> List[Float64]:
        """Own n reconstructed samples in O(n+1) time and space.

        Preserve all borrows. Empty gives empty. Propagate any overflow.
        """
        return self._restore[False, False](0)

    def threshold[
        soft: Bool = False
    ](self, cutoff: Float64) raises HaarError -> List[Float64]:
        """Reconstruct with all details of magnitude <= cutoff removed.

        Soft mode also subtracts cutoff from every retained magnitude.
        Require a finite nonnegative cutoff, including on empty input.
        Own n samples, preserve the low band and all original borrows.
        O(n+1) time and space. Empty gives empty. Propagate overflow.
        """
        if not isfinite(cutoff) or cutoff < 0:
            raise HaarError.threshold
        return self._restore[True, soft](cutoff)
