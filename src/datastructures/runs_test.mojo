"""Wald–Wolfowitz runs above and below a fixed or median threshold."""

from std.bit import pop_count
from std.collections import ImmSpan
from std.math import isfinite, sqrt
from std.memory import pack_bits
from std.sys import Endian
from ._inference import _check_width, _normal_p
from .sample_statistics import sample_median
from .statistics import StatisticsError


@fieldwise_init
struct RunsResult(ImplicitlyCopyable):
    """Owned counts, uncorrected standard score and two-sided normal p-value."""

    var above: Int
    var below: Int
    var runs: Int
    var statistic: Float64
    var p_value: Float64


@inline(.always)
def _bits[width: Int](mask: SIMD[.bool, width]) -> UInt64:
    comptime if width == 8 and Endian.native() == Endian.little:
        return UInt64(pack_bits(mask))
    else:
        var result = UInt64(0)
        comptime for j in range(width):
            result |= UInt64(mask[j]) << UInt64(j)
        return result


def runs_test[
    width: Int = 1
](
    data: ImmSpan[Float64, _], threshold: Float64 = 0
) raises StatisticsError -> RunsResult:
    """Count runs of values strictly above or below a finite threshold.

    Ignore ties and require at least two non-tied values, all data finite.
    If the conditional run count is deterministic, return z = 0 and p = 1.
    Borrow without mutation or retention. O(n) work and O(width) scratch
    for widths 1, 2, 4 and 8. The normal approximation has no correction.
    """
    _check_width[width]()
    if len(data) < 2:
        raise StatisticsError.insufficient_samples
    if not isfinite(threshold):
        raise StatisticsError.nonfinite_input
    var seen = 0
    var above = 0
    var runs = 0
    var last = UInt64(0)
    var i = 0
    comptime if width > 1:
        var ptr = data.unsafe_ptr()
        while i <= len(data) - width:
            # SAFETY: all lanes lie within the scalar-aligned sample.
            var group = ptr.unsafe_load[width=width, alignment=8](i)
            i += width
            if not isfinite(group).reduce_and():
                raise StatisticsError.nonfinite_input
            var known = _bits[width](group.ne(threshold))
            if known == 0:
                continue
            var high = _bits[width](group.gt(threshold))
            if seen == 0:
                # A fictitious opposite predecessor starts the first run.
                var first = known & (UInt64(0) - known)
                last = UInt64((high & first) == 0)
            seen += Int(pop_count(known))
            above += Int(pop_count(high))
            # Double the prefix length each round, carrying a known
            # direction forward only into the still unresolved ties.
            var valid = known
            comptime for step in range(3):
                comptime if (1 << step) < width:
                    high |= (high << UInt64(1 << step)) & ~valid
                    valid |= valid << UInt64(1 << step)
            high |= ~valid & (UInt64(0) - last)
            runs += Int(pop_count(known & (high ^ ((high << 1) | last))))
            last = (high >> UInt64(width - 1)) & 1
    while i < len(data):
        var x = data[i]
        i += 1
        if not isfinite(x):
            raise StatisticsError.nonfinite_input
        if x == threshold:
            continue
        var high = UInt64(x > threshold)
        runs += Int(seen == 0 or high != last)
        last = high
        seen += 1
        above += Int(high)
    if seen < 2:
        raise StatisticsError.insufficient_samples
    var below = seen - above
    var transitions = 2 * Float64(above) * Float64(below) / Float64(seen)
    var z = Float64(0)
    if transitions > 1:
        var variance = transitions * (transitions - 1) / Float64(seen - 1)
        z = (Float64(runs - 1) - transitions) / sqrt(variance)
    return RunsResult(above, below, runs, z, _normal_p(z, .two_sided))


def median_runs_test[
    width: Int = 1
](data: ImmSpan[Float64, _]) raises StatisticsError -> RunsResult:
    """Use the sample median as threshold with the same tie rules as runs_test.

    Require at least two finite observations off the median. Compute the
    median on a private copy and preserve input order. O(n) work and O(n)
    temporary storage plus O(width) lanes. Return an independent result.
    """
    if len(data) < 2:
        raise StatisticsError.insufficient_samples
    return runs_test[width](data, sample_median(data))
