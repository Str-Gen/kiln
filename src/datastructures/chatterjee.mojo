"""Directional rank dependence, with a large-neighborhood sweep."""

from std.bit import pop_count
from std.collections import ImmSpan
from ._compensated import _Compensated
from ._inference import _check_width
from .fenwick_tree import FenwickTree
from .sample_statistics import _finite_ordered, _rank_order
from .statistics import StatisticsError


comptime _Count = SIMD[DType.uint128, 1]


def _jumps[
    width: Int, minima: Bool
](ranks: ImmSpan[Int, _], gap: Int) -> _Count:
    # Each term is between zero and n. Limit the number of additions
    # before widening so even the horizontal sum fits a machine word.
    var n = len(ranks)
    var total = _Count(0)
    var i = gap
    comptime if width > 1:
        var p = ranks.unsafe_ptr()
        var budget = Int.max // n
        while i <= n - width:
            var end = i + min(budget, n - i)
            var acc = SIMD[.int, width](0)
            while i <= end - width:
                # SAFETY: i >= gap and both blocks are in the live list.
                var a = p.unsafe_load[width=width](i - gap)
                var b = p.unsafe_load[width=width](i)
                comptime if minima:
                    acc += a.lt(b).select(a, b)
                else:
                    acc += abs(a - b)
                i += width
            total += _Count(acc.reduce_add())
    while i < n:
        comptime if minima:
            total += _Count(min(ranks[i - gap], ranks[i]))
        else:
            total += _Count(abs(ranks[i] - ranks[i - gap]))
        i += 1
    return total


def _xi[
    width: Int
](
    y: ImmSpan[Float64, _], order: ImmSpan[Int, _]
) raises StatisticsError -> Float64:
    var n = len(y)
    if y[order[0]] == y[order[n - 1]]:
        raise StatisticsError.constant_sample
    var ranks = List[Int](length=n, fill=0)
    var start = 0
    var norm = _Compensated()
    while start < n:
        var end = start + 1
        var v = y[order[start]]
        while end < n and y[order[end]] == v:
            end += 1
        for i in range(start, end):
            ranks[order[i]] = end
        # The upper rank is end, the reversed upper rank is n-start.
        norm.add(Float64(end - start) * Float64(start) * Float64(n - start))
        start = end
    var variation = _jumps[width, False](ranks, 1)
    return 1 - Float64(n) * Float64(variation) / (2 * norm.value())


def _word_count[width: Int](words: ImmSpan[UInt64, _], lo: Int, hi: Int) -> Int:
    var i = lo
    var count: Int
    comptime if width > 1:
        var p = words.unsafe_ptr()
        var lanes = SIMD[.uint64, width](0)
        while i <= hi - width:
            # SAFETY: [lo,hi) holds only complete words in the active set.
            lanes += pop_count(p.unsafe_load[width=width](i))
            i += width
        count = Int(lanes.reduce_add())
    else:
        count = 0
    while i < hi:
        count += Int(pop_count(words[i]))
        i += 1
    return count


def _sweep[
    width: Int, tree: Bool
](order: ImmSpan[Int, _], m: Int) raises StatisticsError -> Float64:
    # Activate positions from largest to smallest rank. Each pair at
    # distance 1..m is counted when its smaller endpoint is activated.
    var n = len(order)
    var total = _Compensated()
    var words = List[UInt64](length=(n + 63) // 64, fill=0)
    try:
        var active = FenwickTree[.int64](len(words) if tree else 0)
        for k in range(n - 1, -1, -1):
            var i = order[k]
            var lo = max(0, i - m)
            var hi = min(n, i + m + 1)
            var a = lo // 64
            var b = (hi - 1) // 64
            var left = words[a] & (~UInt64(0) << UInt64(lo & 63))
            var mask = ~UInt64(0) >> UInt64((-hi) & 63)
            var count: Int
            if a == b:
                count = Int(pop_count(left & mask))
            else:
                count = Int(pop_count(left) + pop_count(words[b] & mask))
                if a + 1 < b:
                    comptime if tree:
                        count += Int(active.range_sum(a + 1, b))
                    else:
                        count += _word_count[width](words, a + 1, b)
            count += max(0, m - (n - 1 - i))
            total.add(Float64(count) * Float64(k + 1))
            words[i // 64] |= UInt64(1) << UInt64(i & 63)
            comptime if tree:
                active.add(i // 64, 1)
    except:
        # The word tree fits whenever the sample fits and each complete
        # range is contained in the active bitset.
        raise StatisticsError.invalid_state
    return total.value()


def _mnn[
    width: Int
](
    y: ImmSpan[Float64, _], order: ImmSpan[Int, _], m: Int
) raises StatisticsError -> Float64:
    var n = len(y)
    for i in range(1, n):
        if y[order[i - 1]] == y[order[i]]:
            raise StatisticsError.tied_sample
    var score: Float64
    # For 2m+1 <= 64 positions, contiguous rank loads avoid building
    # the active set. Beyond this range bound the number of full words.
    if m < 32:
        var ranks = List[Int](length=n, fill=0)
        for i in range(n):
            ranks[order[i]] = i + 1
        # The complete sum is bounded by 31*n*n < 2**125.
        var total = _Count(0)
        for j in range(1, m + 1):
            total += _jumps[width, True](ranks, j)
        for j in range(m):
            total += _Count(ranks[n - 1 - j]) * _Count(m - j)
        score = Float64(total)
    elif m <= 1024:
        # At most 32 complete words per position.
        score = _sweep[width, False](order, m)
    else:
        score = _sweep[width, True](order, m)
    var size = Float64(n)
    var k = Float64(m)
    return 6 * score / ((size + 1) * k * (size + (k + 1) / 4)) - 2


def _evaluate[
    width: Int, neighbors: Bool
](y: ImmSpan[Float64, _], m: Int) raises StatisticsError -> Float64:
    var order = _rank_order(y, _finite_ordered[width](y))
    comptime if neighbors:
        return _mnn[width](y, order, m)
    else:
        return _xi[width](y, order)


def _correlation[
    width: Int, neighbors: Bool
](
    x: ImmSpan[Float64, _], y: ImmSpan[Float64, _], m: Int
) raises StatisticsError -> Float64:
    _check_width[width]()
    if len(x) != len(y):
        raise StatisticsError.length_mismatch
    if len(x) < 2:
        raise StatisticsError.insufficient_samples
    comptime if neighbors:
        if m < 1 or m > len(y):
            raise StatisticsError.invalid_neighbors
    if _finite_ordered[width](x):
        return _evaluate[width, neighbors](y, m)
    var positions = _rank_order(x)
    var ordered = List[Float64](capacity=len(y))
    for pos in positions:
        ordered.append(y[pos])
    return _evaluate[width, neighbors](ordered, m)


def chatterjee_correlation[
    width: Int = 1
](
    x: ImmSpan[Float64, _], y: ImmSpan[Float64, _]
) raises StatisticsError -> Float64:
    """Return Chatterjee's xi of y given x, including tied responses.

    Borrow equal-length finite samples with n >= 2 and nonconstant y.
    Keep input order for equal predictors. The spans may alias and
    remain unchanged. O(n) worst-case work and scratch for fixed keys.
    Width is 1, 2, 4 or 8.
    """
    return _correlation[width, False](x, y, 0)


def chatterjee_correlation_mnn[
    width: Int = 1
](
    x: ImmSpan[Float64, _], y: ImmSpan[Float64, _], neighbors: Int
) raises StatisticsError -> Float64:
    """Return the right-neighbor rank statistic for 1 <= neighbors <= n.

    Borrow equal-length finite samples with n >= 2 and distinct y.
    Keep input order for equal predictors and pad absent neighbors
    with the point itself. Allow aliasing without mutation or retention.
    O(n) work for at most 1024 neighbors, O(n log n) worst case
    overall. O(n) scratch for widths 1, 2, 4 or 8.
    """
    return _correlation[width, True](x, y, neighbors)
