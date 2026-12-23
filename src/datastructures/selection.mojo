"""Worst-case linear order statistics and borrowed smallest-k prefixes."""

from std.bit import log2_floor
from std.collections import ImmSpan, MutSpan
from .bounds import _ascending
from ._integer_partition import _integer_partition


enum SelectionError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid rank, prefix length or interval. The input is unchanged."""

    case invalid_rank
    case invalid_count
    case invalid_interval


comptime _small_limit = 16


def _insertion[
    T: Movable
](values: MutSpan[T, _], less: Some[def(T, T) -> Bool]):
    """Order a bounded group in place using only adjacent swaps."""
    for i in range(1, len(values)):
        var j = i
        while j > 0 and less(values[j], values[j - 1]):
            # SAFETY: 0 < j <= i < len(values).
            values.unsafe_swap_elements(j - 1, j)
            j -= 1


def _median_three[
    T: AnyType
](
    values: ImmSpan[T, _],
    var a: Int,
    var b: Int,
    c: Int,
    less: Some[def(T, T) -> Bool],
) -> Int:
    if less(values[b], values[a]):
        swap(a, b)
    if less(values[c], values[a]):
        return a
    return c if less(values[c], values[b]) else b


def _pivot[
    T: AnyType
](values: ImmSpan[T, _], less: Some[def(T, T) -> Bool]) -> Int:
    """Choose a pivot index from three or nine samples, without moving rows."""
    var n = len(values)
    var mid = n // 2
    if n < 128:
        return _median_three(values, 0, mid, n - 1, less)
    var step = n // 8
    var a = _median_three(values, 0, step, 2 * step, less)
    var b = _median_three(values, mid - step, mid, mid + step, less)
    var c = _median_three(values, n - 1 - 2 * step, n - 1 - step, n - 1, less)
    return _median_three(values, a, b, c, less)


def _edge[
    T: Movable, //, end: Bool
](values: MutSpan[T, _], count: Int, less: Some[def(T, T) -> Bool]):
    """Place the first or last one or two elements by direct scans."""
    var n = len(values)
    for j in range(count):
        var first = 0 if end else j
        var limit = n - j if end else n
        var best = first
        for i in range(first + 1, limit):
            comptime if end:
                if less(values[best], values[i]):
                    best = i
            else:
                if less(values[i], values[best]):
                    best = i
        # SAFETY: j < count <= n, best is in [first, limit).
        values.unsafe_swap_elements(best, limit - 1 if end else first)


def _partition[
    T: Movable
](values: MutSpan[T, _], pivot: Int, less: Some[def(T, T) -> Bool]) -> Tuple[
    Int, Int
]:
    """Return the half-open equivalent block. The input pivot is a live index.
    """
    var last = len(values) - 1
    # SAFETY: reserve the last slot for pivot comparisons until [i,hi)
    # is empty. During the loop 0 <= lo <= i < hi <= last.
    values.unsafe_swap_elements(pivot, last)
    var lo = 0
    var hi = last
    var i = 0
    while i < hi:
        if less(values[i], values[last]):
            if i != lo:
                values.unsafe_swap_elements(i, lo)
            lo += 1
            i += 1
        elif less(values[last], values[i]):
            hi -= 1
            while i < hi and less(values[last], values[hi]):
                hi -= 1
            if i < hi:
                values.unsafe_swap_elements(i, hi)
        else:
            i += 1
    values.unsafe_swap_elements(hi, last)
    return (lo, hi + 1)


def _select[
    T: Movable, //, width: Int = 1
](
    values: MutSpan[T, _],
    rank: Int,
    less: Some[def(T, T) -> Bool],
    var budget: Int,
):
    """Select a validated rank. Budget zero forces deterministic pivots."""
    var left = 0
    var right = len(values)
    while right - left > _small_limit:
        var active = values[left:right]
        var n = len(active)
        var pivot: Int
        var fast = n <= budget
        if fast:
            budget -= n
            pivot = _pivot(active, less)
        else:
            budget = 0
            var groups = 0
            for start in range(0, n, 5):
                var size = min(n - start, 5)
                _insertion(active[start : start + size], less)
                # SAFETY: groups <= start. Neither index lies in an
                # unread group and both point at initialized records.
                active.unsafe_swap_elements(groups, start + size // 2)
                groups += 1
            pivot = groups // 2
            _select(active[:groups], pivot, less, 0)
        var split: Tuple[Int, Int]
        comptime if width > 1:
            if fast and n // width >= 2:
                var integers = rebind[MutSpan[Int, active.origin]](active)
                split = _integer_partition[width](integers, pivot)
            else:
                split = _partition(active, pivot, less)
        else:
            split = _partition(active, pivot, less)
        var (lo, hi) = split
        if rank - left < lo:
            right = left + lo
        elif rank - left >= hi:
            left += hi
        else:
            return
    _insertion(values[left:right], less)


def _sift_down[
    T: Movable
](values: MutSpan[T, _], var root: Int, less: Some[def(T, T) -> Bool]):
    """Restore a max heap below root whose two children are already heaps."""
    var n = len(values)
    while root < n // 2:
        var child = 2 * root + 1
        if child + 1 < n and less(values[child], values[child + 1]):
            child += 1
        if not less(values[root], values[child]):
            break
        # SAFETY: the loop guard guarantees a left child. The right
        # child is chosen only if it exists.
        values.unsafe_swap_elements(root, child)
        root = child


def _heap_sort[
    T: Movable
](values: MutSpan[T, _], less: Some[def(T, T) -> Bool]):
    """Sort the selected prefix in place with a deterministic work bound."""
    for i in range(len(values) // 2 - 1, -1, -1):
        _sift_down(values, i, less)
    for end in range(len(values) - 1, 0, -1):
        # SAFETY: 0 < end < len(values), with the maximum at zero.
        values.unsafe_swap_elements(0, end)
        _sift_down(values[:end], 0, less)


def _order[
    T: Movable
](values: MutSpan[T, _], depth: Int, less: Some[def(T, T) -> Bool]):
    """Order the requested prefix, limiting stack and worst-case sort work."""
    if len(values) <= _small_limit:
        _insertion(values, less)
    elif depth == 0:
        _heap_sort(values, less)
    else:
        var pivot = _pivot(values, less)
        var (lo, hi) = _partition(values, pivot, less)
        _order(values[:lo], depth - 1, less)
        _order(values[hi:], depth - 1, less)


def _nth[
    T: Movable, //, width: Int
](
    values: MutSpan[T, _], rank: Int, less: Some[def(T, T) -> Bool]
) raises SelectionError:
    comptime assert width > 0 and (width & (width - 1)) == 0
    comptime assert width == 1 or T == Int
    if rank < 0 or rank >= len(values):
        raise SelectionError.invalid_rank
    if rank < 2:
        _edge[False](values, rank + 1, less)
    elif len(values) - rank <= 2:
        _edge[True](values, len(values) - rank, less)
    else:
        _select[width](values, rank, less, 4 * min(len(values), Int.max // 4))


def nth_element[
    T: Movable
](
    values: MutSpan[T, _], rank: Int, less: Some[def(T, T) -> Bool]
) raises SelectionError:
    """Rearrange a span around zero-based rank under strict weak order less.

    No earlier value follows the selected value and no later value precedes
    it. Ties are unstable. Invalid ranks, including all on an empty span,
    raise before mutation. No escaping borrows. O(n) comparisons and moves,
    O(log(n+1)) stack and no heap scratch.
    """
    _nth[1](values, rank, less)


def nth_element[
    T: Movable & Comparable, //, *, width: Int = 1
](values: MutSpan[T, _], rank: Int) raises SelectionError:
    """As nth_element with ascending order under <.

    Plain Int allows an optional power-of-two width. Default one.
    Extra scratch is O(width) for vector partitioning.
    """
    _nth[width](values, rank, _ascending[T])


def nth_element[
    T: Movable, K: Movable & Deinitable
](
    values: MutSpan[T, _],
    rank: Int,
    *,
    key: Some[def(T) -> K],
    less: Some[def(K, K) -> Bool],
) raises SelectionError:
    """As nth_element by deterministic projected keys under less."""
    nth_element(values, rank, lambda a, b {key, less}: less(key(a), key(b)))


def nth_element[
    T: Movable, K: Movable & Deinitable & Comparable
](
    values: MutSpan[T, _], rank: Int, *, key: Some[def(T) -> K]
) raises SelectionError:
    """As nth_element by deterministic keys in ascending order."""
    nth_element(values, rank, key=key, less=_ascending[K])


def _prefix[
    T: Movable, origin: MutOrigin, //, ordered: Bool, width: Int
](
    values: MutSpan[T, origin], k: Int, less: Some[def(T, T) -> Bool]
) raises SelectionError -> MutSpan[T, origin]:
    if k < 0 or k > len(values):
        raise SelectionError.invalid_count
    if 0 < k and k < len(values):
        # Select the excluded maximum directly for the n-1 prefix.
        _nth[width](values, k if k == len(values) - 1 else k - 1, less)
    comptime if ordered:
        if k > 1:
            _order(values[:k], 2 * log2_floor(k), less)
    return values[:k]


def smallest_k[
    T: Movable, origin: MutOrigin, //, *, sorted: Bool = False
](
    values: MutSpan[T, origin], k: Int, less: Some[def(T, T) -> Bool]
) raises SelectionError -> MutSpan[T, origin]:
    """Rearrange in place and borrow the first k values under less.

    Supply a strict weak order. The prefix is unordered unless sorted=True.
    Ties are unstable. Invalid k outside [0,n] raises before mutation. Zero
    always gives an empty span, n gives the whole input. End use before
    mutating the owner separately. O(n+1) work plus O(k log(k+1)) if sorted,
    O(log(n+1)) stack and no heap scratch for fixed-cost element operations.
    """
    return _prefix[sorted, 1](values, k, less)


def smallest_k[
    T: Movable & Comparable,
    origin: MutOrigin,
    //,
    *,
    sorted: Bool = False,
    width: Int = 1,
](values: MutSpan[T, origin], k: Int) raises SelectionError -> MutSpan[
    T, origin
]:
    """As smallest_k with ascending order under <.

    Plain Int allows an optional power-of-two width for selection.
    Default one. Extra scratch is O(width) for vector partitioning.
    """
    return _prefix[sorted, width](values, k, _ascending[T])


def smallest_k[
    T: Movable,
    origin: MutOrigin,
    K: Movable & Deinitable,
    //,
    *,
    sorted: Bool = False,
](
    values: MutSpan[T, origin],
    k: Int,
    *,
    key: Some[def(T) -> K],
    less: Some[def(K, K) -> Bool],
) raises SelectionError -> MutSpan[T, origin]:
    """As smallest_k by deterministic projected keys under less."""
    return smallest_k[sorted=sorted](
        values, k, lambda a, b {key, less}: less(key(a), key(b))
    )


def smallest_k[
    T: Movable,
    origin: MutOrigin,
    K: Movable & Deinitable & Comparable,
    //,
    *,
    sorted: Bool = False,
](
    values: MutSpan[T, origin], k: Int, *, key: Some[def(T) -> K]
) raises SelectionError -> MutSpan[T, origin]:
    """As smallest_k by deterministic keys in ascending order."""
    return smallest_k[sorted=sorted](values, k, key=key, less=_ascending[K])
