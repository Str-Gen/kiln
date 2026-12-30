"""Packed Haar transforms. See docs/haar.md."""

from std.collections import Array, ImmSpan, MutSpan
from std.math import isfinite


enum HaarError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid samples, coefficients or out-of-range transforms."""

    case nonfinite
    case overflow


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


def _synthesize[
    w: Int
](src: ImmSpan[Float64, _], dst: MutSpan[Float64, _]) raises HaarError:
    comptime assert w in (1, 2, 4, 8, 16), "invalid Haar width"
    var pairs = len(src) // 2
    var split = len(src) - pairs
    var i = 0
    comptime if w > 1:
        while pairs - i >= w:
            # One complete group in each band gives two full registers
            # of output in a separate buffer of the same length.
            var low = src.unsafe_ptr().unsafe_load[width=w](i)
            var high = src.unsafe_ptr().unsafe_load[width=w](split + i)
            var (a, b) = _pair[w](low, high)
            dst.unsafe_ptr().unsafe_store(
                2 * i, a.shuffle[mask=_interleave[w, 0]()](b)
            )
            dst.unsafe_ptr().unsafe_store(
                2 * i + w, a.shuffle[mask=_interleave[w, 1]()](b)
            )
            i += w
    while i < pairs:
        var (a, b) = _pair[1](src[i], src[split + i])
        dst[2 * i] = a
        dst[2 * i + 1] = b
        i += 1
    if split > pairs:
        dst[2 * pairs] = _carry(src[pairs])


def haar_synthesis[
    width: Int = 4
](bands: ImmSpan[Float64, _]) raises HaarError -> List[Float64]:
    """Recover n samples from low and detail bands in O(n+1) time and space.

    Borrow finite coefficients and own the new result. The unmatched
    low value becomes the last sample. Empty gives empty. Use the same
    widths and error behavior as haar_analysis.
    """
    var result = List[Float64](length=len(bands), fill=0)
    _synthesize[width](bands, MutSpan(result))
    return result^
