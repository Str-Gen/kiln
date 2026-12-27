"""Build bounded ordered sequences, consuming each generated value once."""

from std.collections import Array, ImmSpan
from std.iter import Iterator, StopIteration
from std.sys import size_of


enum BuilderError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid count, unrepresentable or exceeded bound, or wrong extent."""

    case invalid_count
    case capacity_exceeded
    case length_mismatch


struct SequenceBuilder[T: Movable & Deinitable](Movable, Sized):
    """Own a dynamic sequence with a fixed maximum logical length.

    Validate counted operations before generating or copying values.
    Iterator extension stops at the limit. Consume the builder to obtain
    a list or exact-size array.
    """

    var _limit: Int
    var _values: List[Self.T]

    def __init__(
        out self, limit: Int, var prefix: List[Self.T] = []
    ) raises BuilderError:
        """Take an optional prefix without preallocating the upper bound."""
        if limit < 0:
            raise BuilderError.invalid_count
        if limit > Int.max // max(1, size_of[Self.T]()) or len(prefix) > limit:
            raise BuilderError.capacity_exceeded
        self._limit = limit
        self._values = prefix^

    def __len__(self) -> Int:
        """Return the number of initialized elements."""
        return len(self._values)

    def remaining(self) -> Int:
        """Return the maximum admissible suffix length."""
        return self._limit - len(self)

    def _check(self, count: Int) raises BuilderError:
        if count < 0:
            raise BuilderError.invalid_count
        if count > self.remaining():
            raise BuilderError.capacity_exceeded

    def _reserve(mut self, count: Int):
        # The checked count fits. Double the old capacity only within
        # the bound, keeping small successive batches amortized linear.
        var target = len(self) + count
        var capacity = self._values.capacity()
        if target > capacity:
            var growth = min(capacity, self._limit - capacity)
            self._values.reserve(max(target, capacity + growth))

    def repeat(
        mut self, count: Int, value: Self.T
    ) raises BuilderError where conforms_to(Self.T, Copyable & Deinitable):
        """Append count independent copies, preserving the existing prefix."""
        self._check(count)
        self._values.resize(len(self) + count, value)

    def generate(
        mut self, count: Int, make: Some[def() -> Self.T]
    ) raises BuilderError:
        """Call make once per position in order. Take ownership of each value.
        """
        self._check(count)
        if count and not self._values.capacity():
            self._values = List[Self.T](
                length=count, fill_with=lambda (i: Int) {make} -> Self.T: make()
            )
            return
        self._reserve(count)
        for _ in range(count):
            self._values.append(make())

    def extend[
        I: Iterator
    ](mut self, mut source: I) -> Int where I.Element == Self.T:
        """Pull owned elements up to the limit and return the number appended.

        Never pull beyond the last inserted element when full. On earlier
        exhaustion keep the accepted prefix. The caller retains the cursor.
        """
        var before = len(self)
        if self.remaining():
            self._reserve(min(self.remaining(), max(0, source.bounds()[0])))
        while self.remaining():
            try:
                self._values.append(rebind_var[Self.T](next(source)))
            except StopIteration:
                break
        return len(self) - before

    def extend(
        mut self, source: ImmSpan[Self.T, _]
    ) -> Int where conforms_to(Self.T, Copyable):
        """Copy the fitting prefix of a borrowed span. Return its length."""
        var n = min(len(source), self.remaining())
        self._values.extend(source[:n])
        return n

    def finish(deinit self) -> List[Self.T]:
        """Transfer all elements and the allocation in O(1) time."""
        return self._values^

    def finish_array[
        n: Int
    ](deinit self) raises BuilderError -> Array[Self.T, n]:
        """Consume the sequence into an exact-size array in O(n) time.

        On mismatch release every stored value and raise length_mismatch.
        """
        if len(self) != n:
            raise BuilderError.length_mismatch
        var cursor = iter(self._values^)

        def take(i: Int) raises BuilderError {mut cursor} -> Self.T:
            try:
                return next(cursor)
            except StopIteration:
                raise BuilderError.length_mismatch

        return Array[Self.T, n](fill_with=take)
