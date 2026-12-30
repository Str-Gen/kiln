"""Deterministic sampling and stable bucket distribution."""

from std.bit import pop_count
from std.collections import ImmSpan, MutSpan
from std.runtime import parallelism_level
from std.runtime._asyncrt import TaskGroup
from std.sys import simd_width_of
from ._lane_mask import _lane_mask
from .bounds import _bound_index
from .permutation import _apply_destinations


enum SampleSortError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid sampling parameters, unordered boundaries or invalid keys."""

    case invalid_size
    case unordered_cuts
    case unordered_key


def _select_cuts[
    T: Copyable & Deinitable
](
    values: ImmSpan[T, _],
    buckets: Int,
    oversample: Int,
    less: Some[def(T, T) -> Bool],
) raises SampleSortError -> List[T]:
    if buckets < 1 or oversample < 1:
        raise SampleSortError.invalid_size
    var n = len(values)
    var b = max(1, min(n, buckets))
    var result = List[T](capacity=b - 1)
    if b == 1:
        return result^

    # No overflow even if both caller-supplied sizes equal Int.max.
    var m = n if oversample > n // b else b * oversample
    var sample = List[T](capacity=m)
    for j in range(m):
        # floor((2j+1)n/(2m)) with a single widened product.
        var index = Int((Int128(j) * Int128(n) + Int128(n // 2)) // Int128(m))
        sample.append(values[index].copy())
    sort[stable=True](sample, less)
    for i in range(1, b):
        var rank = Int((Int128(i) * Int128(m) - 1) // Int128(b))
        result.append(sample[rank].copy())
    return result^


def _copy_cuts[
    T: Copyable & Deinitable
](
    cuts: ImmSpan[T, _], less: Some[def(T, T) -> Bool]
) raises SampleSortError -> List[T]:
    var result = List[T](capacity=len(cuts))
    for i in range(len(cuts)):
        if i and less(cuts[i], cuts[i - 1]):
            raise SampleSortError.unordered_cuts
        result.append(cuts[i].copy())
    return result^


trait SampleOrder:
    """A pure strict weak ordering for potentially non-comparable keys."""

    comptime Key: Copyable & Deinitable
    """An owned key type supporting independent copies."""

    @staticmethod
    def less(a: Self.Key, b: Self.Key) -> Bool:
        """Return whether a strictly precedes b, without retaining either."""
        ...


struct OrderedSplitters[Order: SampleOrder](Copyable, Movable):
    """Own b-1 cuts under a fixed order. Copy in O(b), move in O(1)."""

    comptime Key = Self.Order.Key
    var _cuts: List[Self.Key]

    @staticmethod
    @inline(.always)
    def _before(a: Self.Key, b: Self.Key) -> Bool:
        return Self.Order.less(a, b)

    def __init__(
        out self,
        values: ImmSpan[Self.Key, _],
        buckets: Int,
        *,
        oversample: Int = 8,
    ) raises SampleSortError:
        """Sample ordered cuts as for SampleSplitters, using Order.less.

        Require positive sizes. Empty input yields one bucket. With m
        samples take O(1+m log(m+1)) work and O(m) scratch. No input
        borrow escapes.
        """
        self._cuts = _select_cuts(values, buckets, oversample, Self._before)

    def __init__(
        out self, *, cuts: ImmSpan[Self.Key, _]
    ) raises SampleSortError:
        """Copy k cuts and reject inversions in O(1+k) work and space.

        Accept equivalent cuts. Empty input yields one bucket.
        """
        self._cuts = _copy_cuts(cuts, Self._before)

    def cuts(self) -> ImmSpan[Self.Key, origin_of(self._cuts[0])]:
        """Borrow all cuts until move or drop in O(1). May be empty."""
        return self._cuts

    def bucket_count(self) -> Int:
        """Return one plus the number of cuts in O(1)."""
        return len(self._cuts) + 1

    @inline(.always)
    def bucket(self, value: Self.Key) -> Int:
        """Count cuts strictly before value. Equivalent keys go left.

        O(1+log b) time and O(1) scratch. No cuts gives zero. No changes
        or retained references.
        """
        return _bound_index(self.cuts(), value, Self._before)

    def counts(self, values: ImmSpan[Self.Key, _]) -> List[Int]:
        """Borrow n keys and return b counts, all zero for empty input.

        O(b+n(1+log b)) work and O(1) extra space beyond the output.
        """
        return _bucket_counts(self.cuts(), values, Self._before)

    def scatter(self, values: MutSpan[Self.Key, _]) -> List[Int]:
        """Stably group values in place and return b+1 bucket boundaries.

        All boundaries are zero on empty input. Positions can change.
        O(b+n(1+log b)) work, n temporary indices, no record copies.
        """
        return _scatter_keys(self.cuts(), values, Self._before)

    def scatter[
        U: Movable
    ](
        self, values: MutSpan[U, _], *, key: Some[def(U) raises -> Self.Key]
    ) raises -> List[Int]:
        """Group as above with one key call per record, in input order.

        No calls for empty input. Errors leave positions intact. Supports
        move-only records and adds only the projection costs.
        """
        return _scatter_projected(self.cuts(), values, Self._before, key)


def _bucket_counts[
    T: AnyType
](
    cuts: ImmSpan[T, _], values: ImmSpan[T, _], less: Some[def(T, T) -> Bool]
) -> List[Int]:
    var result = List[Int](length=len(cuts) + 1, fill=0)
    for value in values:
        result[_bound_index(cuts, value, less)] += 1
    return result^


struct SampleSplitters[
    T: Comparable & Copyable & Deinitable, *, descending: Bool = False
](Copyable, Movable):
    """Owned ordered boundaries. Copies take O(b) work and space for b
    buckets. Moving takes O(1). Require a strict weak ordering for T.
    """

    var _cuts: List[Self.T]

    @staticmethod
    @inline(.always)
    def _before(a: Self.T, b: Self.T) -> Bool:
        comptime if Self.descending:
            return b < a
        else:
            return a < b

    def __init__(
        out self,
        values: ImmSpan[Self.T, _],
        buckets: Int,
        *,
        oversample: Int = 8,
    ) raises SampleSortError:
        """Choose cuts at regular sample quantiles without changing values.

        Require positive parameters. Use b = min(buckets, n), at least
        one even when empty. One bucket uses no cuts. Otherwise take m =
        min(n, b*oversample) spaced samples. O(1+m log(m+1)) work and
        O(m) temporary space plus the b-1 owned cuts.
        """
        self._cuts = _select_cuts(values, buckets, oversample, Self._before)

    def __init__(out self, *, cuts: ImmSpan[Self.T, _]) raises SampleSortError:
        """Copy already ordered cuts in O(1+k) work and space for k cuts.

        Empty creates one bucket. Allow repeats and reject inversions.
        """
        self._cuts = _copy_cuts(cuts, Self._before)

    def cuts(self) -> ImmSpan[Self.T, origin_of(self._cuts[0])]:
        """Borrow all cuts until move or drop in O(1). May be empty."""
        return self._cuts

    def bucket_count(self) -> Int:
        """Return one plus the number of cuts in O(1)."""
        return len(self._cuts) + 1

    @inline(.always)
    def bucket(self, value: Self.T) -> Int:
        """Count cuts strictly before value. Equal keys go left.

        O(1+log b) time and O(1) scratch. No cuts gives zero. No changes
        or retained references.
        """
        return _bound_index(self.cuts(), value, Self._before)

    def counts(self, values: ImmSpan[Self.T, _]) -> List[Int]:
        """Borrow n keys and return b counts, all zero for empty input.

        O(b+n(1+log b)) work and O(1) extra space beyond the output.
        """
        return _bucket_counts(self.cuts(), values, Self._before)

    def scatter(self, values: MutSpan[Self.T, _]) -> List[Int]:
        """Stably group values in place and return b+1 bucket boundaries.

        All boundaries are zero on empty input. Positions can change.
        O(b+n(1+log b)) work, n temporary indices, no record copies.
        """
        return _scatter_keys(self.cuts(), values, Self._before)

    def scatter[
        U: Movable
    ](
        self, values: MutSpan[U, _], *, key: Some[def(U) raises -> Self.T]
    ) raises -> List[Int]:
        """Group as above with one key call per record, in input order.

        No calls for empty input. Errors leave positions intact. Supports
        move-only records and adds only the projection costs.
        """
        return _scatter_projected(self.cuts(), values, Self._before, key)


def _scatter_keys[
    T: Movable
](
    cuts: ImmSpan[T, _], values: MutSpan[T, _], less: Some[def(T, T) -> Bool]
) -> List[Int]:
    var labels = List[Int](capacity=len(values))
    for i in range(len(values)):
        labels.append(_bound_index(cuts, values[i], less))
    return _distribute(values, labels^, len(cuts) + 1)


def _scatter_projected[
    T: Movable & Deinitable, U: Movable
](
    cuts: ImmSpan[T, _],
    values: MutSpan[U, _],
    less: Some[def(T, T) -> Bool],
    key: Some[def(U) raises -> T],
) raises -> List[Int]:
    # Finish all fallible work before the first record transfer.
    var labels = List[Int](capacity=len(values))
    for i in range(len(values)):
        labels.append(_bound_index(cuts, key(values[i]), less))
    return _distribute(values, labels^, len(cuts) + 1)


def _distribute[
    T: Movable
](values: MutSpan[T, _], var labels: List[Int], buckets: Int) -> List[Int]:
    var offsets = _bucket_destinations(labels, buckets)
    _apply_destinations(values, labels)
    return offsets^


def _bucket_destinations(mut labels: List[Int], buckets: Int) -> List[Int]:
    # Turn bucket labels into a stable bijection from source to output.
    # The spare leading zero lets the same table hold final endpoints.
    var offsets = List[Int](length=buckets + 1, fill=0)
    for label in labels:
        offsets[label + 1] += 1
    var total = 0
    for j in range(1, len(offsets)):
        var count = offsets[j]
        offsets[j] = total
        total += count
    for i in range(len(labels)):
        var j = labels[i] + 1
        labels[i] = offsets[j]
        offsets[j] += 1
    return offsets^


def bucket_counts_simd[
    d: DType, descending: Bool, //, width: Int = simd_width_of[d]()
](
    plan: SampleSplitters[Scalar[d], descending=descending],
    values: ImmSpan[Scalar[d], _],
) -> List[Int]:
    """Count borrowed numeric keys with the same ordering as plan.counts.

    For at most 16 cuts scan once per cut, with scalar tails and no
    padding. O(b+n(b-1)) lane work and O(width) extra space. Use binary
    counts for width one, shorter inputs and more cuts. No NaNs.
    """
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid bucket width"
    var n = len(values)
    var cuts = plan.cuts()
    if width == 1 or n < width or len(cuts) > 16:
        return plan.counts(values)
    var result = List[Int](capacity=plan.bucket_count())
    var remaining = n
    for cut in cuts:
        # Count a nested suffix of the key order. No conflicting writes.
        var after = 0
        var i = 0
        while n - i >= width:
            # SAFETY: only complete groups with scalar alignment.
            var group = values.unsafe_ptr().unsafe_load[width=width](i)
            comptime if descending:
                after += Int(pop_count(_lane_mask(group.lt(cut))))
            else:
                after += Int(pop_count(_lane_mask(group.gt(cut))))
            i += width
        while i < n:
            after += Int(plan._before(cut, values[i]))
            i += 1
        result.append(remaining - after)
        remaining = after
    result.append(remaining)
    return result^


@fieldwise_init
struct _Position[d: DType](ImplicitlyCopyable):
    var key: Scalar[Self.d]
    var source: Int


__async def _run_block[F: def(Int) -> None](ref work: F, block: Int):
    work(block)


def _stage(work: Some[def(Int) -> None], blocks: Int):
    # The callable, its captures and backing storage outlive every task.
    # Only the comparator overload may call user code here. Its contract
    # requires a pure comparator safe for concurrent reads.
    if blocks == 1:
        work(0)
        return
    var group = TaskGroup()
    for block in range(1, blocks):
        group.create_task(_run_block(work, block))
    work(0)
    group.wait()


def _worker_count(n: Int, workers: Int) -> Int:
    return max(1, min(workers, 32, n // 65536, parallelism_level()))


struct _SampleOrder[d: DType, descending: Bool, width: Int]:
    comptime Key = Scalar[Self.d]
    comptime Entry = _Position[Self.d]
    comptime Plan = SampleSplitters[Self.Key, descending=Self.descending]

    @staticmethod
    @inline(.always)
    def _less(a: Self.Entry, b: Self.Entry) -> Bool:
        return Self.Plan._before(a.key, b.key)

    @staticmethod
    def _label(
        keys: ImmSpan[Self.Key, _],
        plan: Self.Plan,
        inclusive: List[Bool],
        labels: MutPointer[UInt8, _],
        counts: MutPointer[Int, _],
    ):
        var cuts = plan.cuts()
        var i = 0
        comptime w = Self.width
        comptime if w > 1:
            while len(keys) - i >= w:
                # SAFETY: only complete groups within this block. There
                # are at most 63 cuts, hence no byte counter can overflow.
                var group = keys.unsafe_ptr().unsafe_load[width=w](i)
                var ids = SIMD[.uint8, w](0)
                for j in range(len(cuts)):
                    var advance: SIMD[.bool, w]
                    comptime if Self.descending:
                        advance = group.le(cuts[j]) if inclusive[
                            j
                        ] else group.lt(cuts[j])
                    else:
                        advance = group.ge(cuts[j]) if inclusive[
                            j
                        ] else group.gt(cuts[j])
                    ids += advance.cast[.uint8]()
                labels.unsafe_store[width=w](i, ids)
                comptime for lane in range(w):
                    counts.unsafe_offset(Int(ids[lane]))[] += 1
                i += w
        while i < len(keys):
            var b = plan.bucket(keys[i])
            if b < len(cuts) and inclusive[b] and keys[i] == cuts[b]:
                b += 1
            labels.unsafe_store(i, UInt8(b))
            counts.unsafe_offset(b)[] += 1
            i += 1

    @staticmethod
    def order(
        keys: ImmSpan[Self.Key, _], workers: Int
    ) raises SampleSortError -> List[Self.Entry]:
        var n = len(keys)
        var ordered = List[Self.Entry](unsafe_uninit_length=n)
        if n < 4096:
            for i in range(n):
                ordered[i] = Self.Entry(keys[i], i)
            sort[stable=True](ordered, Self._less)
            return ordered^

        var p = _worker_count(n, workers)
        var chunk = n // p
        var b = max(8, 2 * p)
        var plan = Self.Plan(keys, b)
        var cuts = plan.cuts()
        # At a run of equivalent cuts make only the first test inclusive.
        # This leaves the next bucket exclusively for that repeated key.
        var inclusive = List[Bool](length=b - 1, fill=False)
        for j in range(b - 2):
            inclusive[j] = cuts[j] == cuts[j + 1] and (
                j == 0 or cuts[j - 1] != cuts[j]
            )
        var labels = List[UInt8](unsafe_uninit_length=n)
        var table = List[Int](length=p * b, fill=0)
        var label_ptr = labels.unsafe_ptr()
        var table_ptr = table.unsafe_ptr()

        def classify(
            block: Int,
        ) {n, p, b, chunk, keys, plan, inclusive, label_ptr, table_ptr}:
            var first = block * chunk
            var end = n if block + 1 == p else first + chunk
            # SAFETY: one private b-wide row and one disjoint label span.
            Self._label(
                keys[first:end],
                plan,
                inclusive,
                label_ptr.unsafe_offset(first),
                table_ptr.unsafe_offset(block * b),
            )

        _stage(classify, p)
        var offsets = List[Int](capacity=b + 1)
        var pos = 0
        for bucket in range(b):
            offsets.append(pos)
            for block in range(p):
                var slot = block * b + bucket
                var count = table[slot]
                table[slot] = pos
                pos += count
        offsets.append(pos)
        var out_ptr = ordered.unsafe_ptr()

        def place(
            block: Int,
        ) {n, p, b, chunk, keys, labels, table_ptr, out_ptr}:
            var first = block * chunk
            var end = n if block + 1 == p else first + chunk
            for i in range(first, end):
                # SAFETY: the prefix sum reserved exactly this block's
                # share of each bucket. Every slot is written once.
                ref cursor = table_ptr.unsafe_offset(
                    block * b + Int(labels[i])
                )[]
                out_ptr.unsafe_offset(cursor)[] = Self.Entry(keys[i], i)
                cursor += 1

        _stage(place, p)

        def finish(block: Int) {p, b, offsets, cuts, out_ptr}:
            for j in range(block, b, p):
                var first = offsets[j]
                var size = offsets[j + 1] - first
                if size < 2:
                    continue
                if j > 0 and j + 1 < b and cuts[j - 1] == cuts[j]:
                    continue
                # SAFETY: all entries are initialized. Each worker owns
                # disjoint whole buckets until the end of this stage.
                var part = MutSpan(
                    unsafe_ptr=out_ptr.unsafe_offset(first), length=size
                )
                sort[stable=True](part, Self._less)

        _stage(finish, p)
        return ordered^


def sample_sort[
    T: Movable, d: DType, //, *, descending: Bool = False, width: Int = 1
](
    values: MutSpan[T, _],
    key: Some[def(T) raises -> Scalar[d]],
    *,
    workers: Int = 1,
) raises:
    """Stably sort movable values by scalar key. Require positive workers.

    For n below two do nothing. Otherwise project once in input order.
    Reject NaNs or a failing projection before moving any record. Keys and
    indices alone can be processed concurrently, with workers including
    the caller. Positions may change. O(1+n log(n+1)) worst-case work and
    O(1+n) scratch with bounded worker tables, plus projection and moves.
    """
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid sample width"
    if workers < 1:
        raise SampleSortError.invalid_size
    var n = len(values)
    if n < 2:
        return
    comptime Order = _SampleOrder[d, descending, width]
    var keys = List[Scalar[d]](capacity=n)
    var sorted = True
    for i in range(n):
        var x = key(values[i])
        comptime if d.is_floating_point():
            if x != x:
                raise SampleSortError.unordered_key
        if i and Order.Plan._before(x, keys[i - 1]):
            sorted = False
        keys.append(x)
    if sorted:
        return
    var ordered = Order.order(keys, workers)
    var destinations = List[Int](unsafe_uninit_length=n)
    for i in range(n):
        destinations[ordered[i].source] = i
    _apply_destinations(values, destinations)


def sample_sort[
    d: DType, //, *, descending: Bool = False, width: Int = 1
](values: MutSpan[Scalar[d], _], *, workers: Int = 1) raises SampleSortError:
    """Sort numeric values by identity with the same bounds and checks.

    Read the span directly, then write the ordered keys in one pass.
    Empty and singleton inputs are unchanged. No references escape.
    """
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid sample width"
    if workers < 1:
        raise SampleSortError.invalid_size
    if len(values) < 2:
        return
    comptime Order = _SampleOrder[d, descending, width]
    var sorted = True
    for i in range(len(values)):
        comptime if d.is_floating_point():
            if values[i] != values[i]:
                raise SampleSortError.unordered_key
        if i and Order.Plan._before(values[i], values[i - 1]):
            sorted = False
    if sorted:
        return
    var ordered = Order.order(values, workers)
    for i in range(len(values)):
        values[i] = ordered[i].key


def _ordered_destinations[
    Order: SampleOrder
](keys: ImmSpan[Order.Key, _], workers: Int) raises SampleSortError -> List[
    Int
]:
    var n = len(keys)
    var first = 1
    while first < n and not Order.less(keys[first], keys[first - 1]):
        first += 1
    if first >= n:
        return List[Int]()

    var indices = List[Int](unsafe_uninit_length=n)
    var destinations = List[Int](capacity=n)

    def before(a: Int, b: Int) {keys} -> Bool:
        return Order.less(keys[a], keys[b])

    if n < 4096:
        for i in range(n):
            indices[i] = i
        sort[stable=True](indices, before)
        destinations.resize(n, 0)
    else:
        var p = _worker_count(n, workers)
        var b = max(8, 2 * p)
        var plan = OrderedSplitters[Order](keys, b)
        # Mark the start of each repeated equivalence class. At most
        # 64 buckets, so even the final bucket has a valid bit index.
        var cuts = plan.cuts()
        var repeated = UInt64(0)
        for j in range(b - 2):
            if not Order.less(cuts[j], cuts[j + 1]) and (
                j == 0 or Order.less(cuts[j - 1], cuts[j])
            ):
                repeated |= UInt64(1) << UInt64(j)
        if repeated == 0:
            for i in range(n):
                destinations.append(plan.bucket(keys[i]))
        else:
            for i in range(n):
                var bucket = plan.bucket(keys[i])
                # Lower bound already excludes cut < key. The next
                # bucket would be empty, so give it just these ties.
                if (repeated >> UInt64(bucket)) & 1 and not Order.less(
                    keys[i], cuts[bucket]
                ):
                    bucket += 1
                destinations.append(bucket)
        var offsets = _bucket_destinations(destinations, b)
        for i in range(n):
            indices[destinations[i]] = i
        var ptr = indices.unsafe_ptr()

        def finish(block: Int) {b, p, offsets, ptr, before, repeated}:
            for j in range(block, b, p):
                if j and (repeated >> UInt64(j - 1)) & 1:
                    continue
                var start = offsets[j]
                var size = offsets[j + 1] - start
                if size > 1:
                    # SAFETY: all positions were filled exactly once.
                    # Each block owns disjoint complete index buckets.
                    var part = MutSpan(
                        unsafe_ptr=ptr.unsafe_offset(start), length=size
                    )
                    sort[stable=True](part, before)

        _stage(finish, p)

    # Reuse the label array for the final inverse permutation.
    for i in range(n):
        destinations[indices[i]] = i
    return destinations^


def sample_sort_by[
    Order: SampleOrder
](values: MutSpan[Order.Key, _], *, workers: Int = 1) raises SampleSortError:
    """Stably sort keys in place. Require positive workers even when empty.

    Use a strict weak order, safe for concurrent comparisons if workers
    exceeds one. Empty or singleton input makes no calls. Positions can
    change. No borrows escape. Worst-case O(1+n log(n+1)) work and
    O(1+n) scratch assuming constant-time key operations.
    """
    if workers < 1:
        raise SampleSortError.invalid_size
    var dest = _ordered_destinations[Order](values.as_imm(), workers)
    if dest:
        _apply_destinations(values, dest)


def sample_sort_by[
    T: Movable, //, Order: SampleOrder
](
    values: MutSpan[T, _],
    *,
    key: Some[def(T) raises -> Order.Key],
    workers: Int = 1,
) raises:
    """Stably sort records by owned keys, under the same worker contract.

    With at least two records, project once in input order on the caller.
    On failure keep positions intact. Success can change positions. No
    borrows escape. O(1+n log(n+1)) worst-case work and O(1+n) scratch
    outside projection, comparisons and moves.
    """
    if workers < 1:
        raise SampleSortError.invalid_size
    if len(values) < 2:
        return
    var keys = List[Order.Key](capacity=len(values))
    for i in range(len(values)):
        keys.append(key(values[i]))
    var dest = _ordered_destinations[Order](keys, workers)
    if dest:
        _apply_destinations(values, dest)
