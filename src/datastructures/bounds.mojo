"""Binary search on borrowed sorted spans. See docs/bounds.md."""

from std.collections import ImmSpan


def _bound_index[
    T: AnyType, K: AnyType
](
    values: ImmSpan[T, _],
    probe: K,
    before: Some[def(T, K) -> Bool],
    start: Int = 0,
) -> Int:
    """Find the first false position when [0, start) is known true."""
    var lo = start
    var hi = len(values)
    while lo < hi:
        # [0, lo) precedes the boundary and [hi, n) does not.
        var mid = lo + (hi - lo) // 2
        if before(values[mid], probe):
            lo = mid + 1
        else:
            hi = mid
    return lo


def _equal_indices[
    T: AnyType, K: AnyType
](
    values: ImmSpan[T, _],
    probe: K,
    before: Some[def(T, K) -> Bool],
    through: Some[def(T, K) -> Bool],
) -> Tuple[Int, Int]:
    var lo = _bound_index(values, probe, before)
    if lo == len(values) or not through(values[lo], probe):
        return (lo, lo)
    return (lo, _gallop_index(values, probe, through, lo))


def _gallop_index[
    T: AnyType, K: AnyType
](
    values: ImmSpan[T, _],
    probe: K,
    before: Some[def(T, K) -> Bool],
    lo: Int,
) -> Int:
    """Find the first false position when [0, lo] is known true."""
    # Resolve singleton runs without a second search. For longer runs,
    # check whether the entire suffix also satisfies the predicate.
    var first = lo + 1
    if first == len(values) or not before(values[first], probe):
        return first
    var last = len(values) - 1
    if first == last or before(values[last], probe):
        return len(values)
    first += 1
    var distance = 2
    while distance < last - lo:
        var i = lo + distance
        if not before(values[i], probe):
            last = i
            break
        first = i + 1
        distance += min(distance, last - i)
    return _bound_index(values[:last], probe, before, first)


def _ascending[T: Comparable](a: T, b: T) -> Bool:
    return a < b


def lower_bound[T: Comparable](values: ImmSpan[T, _], probe: T) -> Int:
    """First position with value >= probe under <, or n. Empty gives zero.

    Borrow sorted ascending values without mutation. O(log(n+1)) comparisons
    and O(1) scratch. No references escape.
    """
    return _bound_index(values, probe, _ascending[T])


def lower_bound[
    T: AnyType
](values: ImmSpan[T, _], probe: T, less: Some[def(T, T) -> Bool]) -> Int:
    """As lower_bound, with values sorted by the strict weak order less."""
    return _bound_index(values, probe, less)


def lower_bound[
    T: AnyType, K: Movable & Deinitable & Comparable
](values: ImmSpan[T, _], probe: K, *, key: Some[def(T) -> K]) -> Int:
    """As lower_bound on ascending keys. Project only probed elements."""
    return lower_bound(values, probe, key=key, less=_ascending[K])


def lower_bound[
    T: AnyType, K: Movable & Deinitable
](
    values: ImmSpan[T, _],
    probe: K,
    *,
    key: Some[def(T) -> K],
    less: Some[def(K, K) -> Bool],
) -> Int:
    """As lower_bound on keys sorted by less. Project only probed elements."""
    return _bound_index(values, probe, lambda x, q {key, less}: less(key(x), q))


def upper_bound[T: Comparable](values: ImmSpan[T, _], probe: T) -> Int:
    """First position with probe < value, or n. Empty gives zero.

    Borrow sorted ascending values without mutation. O(log(n+1)) comparisons
    and O(1) scratch. No references escape.
    """
    return upper_bound(values, probe, _ascending[T])


def upper_bound[
    T: AnyType
](values: ImmSpan[T, _], probe: T, less: Some[def(T, T) -> Bool]) -> Int:
    """As upper_bound, with values sorted by the strict weak order less."""
    return _bound_index(values, probe, lambda x, q {less}: not less(q, x))


def upper_bound[
    T: AnyType, K: Movable & Deinitable & Comparable
](values: ImmSpan[T, _], probe: K, *, key: Some[def(T) -> K]) -> Int:
    """As upper_bound on ascending keys. Project only probed elements."""
    return upper_bound(values, probe, key=key, less=_ascending[K])


def upper_bound[
    T: AnyType, K: Movable & Deinitable
](
    values: ImmSpan[T, _],
    probe: K,
    *,
    key: Some[def(T) -> K],
    less: Some[def(K, K) -> Bool],
) -> Int:
    """As upper_bound on keys sorted by less. Project only probed elements."""
    return _bound_index(
        values, probe, lambda x, q {key, less}: not less(q, key(x))
    )


def equal_range[
    T: Comparable
](values: ImmSpan[T, _], probe: T) -> Tuple[Int, Int]:
    """Half-open offsets of keys equivalent under <. Empty gives (0, 0).

    For absent probes both offsets equal the insertion position. Borrow
    ascending values without mutation. O(log(n+1)) comparisons, O(1)
    scratch and no escaping references.
    """
    return equal_range(values, probe, _ascending[T])


def equal_range[
    T: AnyType
](values: ImmSpan[T, _], probe: T, less: Some[def(T, T) -> Bool]) -> Tuple[
    Int, Int
]:
    """As equal_range, with values sorted by the strict weak order less."""
    return _equal_indices(
        values, probe, less, lambda x, q {less}: not less(q, x)
    )


def equal_range[
    T: AnyType, K: Movable & Deinitable & Comparable
](values: ImmSpan[T, _], probe: K, *, key: Some[def(T) -> K]) -> Tuple[
    Int, Int
]:
    """As equal_range on ascending keys. Project only probed elements."""
    return equal_range(values, probe, key=key, less=_ascending[K])


def equal_range[
    T: AnyType, K: Movable & Deinitable
](
    values: ImmSpan[T, _],
    probe: K,
    *,
    key: Some[def(T) -> K],
    less: Some[def(K, K) -> Bool],
) -> Tuple[Int, Int]:
    """As equal_range on keys sorted by less. Project only probed elements."""
    return _equal_indices(
        values,
        probe,
        lambda x, q {key, less}: less(key(x), q),
        lambda x, q {key, less}: not less(q, key(x)),
    )
