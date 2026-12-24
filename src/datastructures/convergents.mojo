"""Simple continued fractions of exact rational inputs."""


comptime _Wide = SIMD[DType.int128, 1]


enum ConvergentError(Equatable, ImplicitlyCopyable, Writable):
    """The input, budget or next exact convergent cannot be represented."""

    case zero_denominator
    case invalid_budget
    case invalid_coefficient
    case out_of_range


@fieldwise_init
struct Convergent(Equatable, ImplicitlyCopyable, Writable):
    """A simple coefficient and its reduced fraction with positive denominator.
    """

    var coefficient: Int64
    var numerator: Int64
    var denominator: Int64

    def __eq__(self, other: Self) -> Bool:
        """Compare all three fields in O(1)."""
        return (
            self.coefficient == other.coefficient
            and self.numerator == other.numerator
            and self.denominator == other.denominator
        )

    def write_to(self, mut writer: Some[Writer]):
        """Write the coefficient and rational value in bounded work."""
        writer.write(
            self.coefficient, " -> ", self.numerator, "/", self.denominator
        )


struct ConvergentBuilder[width: Int = 1](Copyable, Movable, Sized):
    """Consume simple partial quotients with checked Int64 results."""

    var _old: SIMD[DType.int64, 2]
    var _last: SIMD[DType.int64, 2]
    var _count: Int

    def __init__(out self):
        """Begin the empty recurrence in O(1)."""
        comptime assert (
            Self.width == 1 or Self.width == 2
        ), "convergent width must be 1 or 2"
        self._old = SIMD[DType.int64, 2](0, 1)
        self._last = SIMD[DType.int64, 2](1, 0)
        self._count = 0

    def __len__(self) -> Int:
        """Return the number of accepted coefficients in O(1)."""
        return self._count

    def push(mut self, coefficient: Int64) raises ConvergentError -> Convergent:
        """Append a quotient in O(1), strictly positive after the first.

        Return an owned snapshot. Invalid coefficients or an out-of-range
        numerator or denominator leave this builder unchanged.
        """
        if not self._count:
            # The first denominator is always one, even for Int64.min.
            self._old = self._last
            self._last = SIMD[.int64, 2](coefficient, 1)
            self._count = 1
            return Convergent(coefficient, coefficient, 1)
        if coefficient <= 0:
            raise ConvergentError.invalid_coefficient
        comptime V = SIMD[DType.int128, 2]
        var next = V(0)
        comptime if Self.width == 2:
            next = (
                self._last.cast[DType.int128]() * V(_Wide(coefficient))
                + self._old.cast[DType.int128]()
            )
        else:
            comptime for i in range(2):
                next[i] = _Wide(self._last[i]) * _Wide(coefficient) + _Wide(
                    self._old[i]
                )
        if (
            next.lt(V(_Wide(Int64.min))) | next.gt(V(_Wide(Int64.max)))
        ).reduce_or():
            raise ConvergentError.out_of_range
        self._old = self._last
        self._last = next.cast[DType.int64]()
        self._count += 1
        return Convergent(coefficient, self._last[0], self._last[1])


def simple_convergents[
    width: Int = 1
](
    numerator: Int64,
    denominator: Int64,
    max_terms: Int,
) raises ConvergentError -> List[Convergent]:
    """Return up to max_terms canonical simple convergents of a rational.

    Require nonzero denominator and a positive limit. Normalize the sign
    and use floor quotients. Stop when exact or when the budget is used.
    Reject an emitted quotient or reduced component outside Int64.
    No mutation. Return a fresh, nonempty list in O(k) time and space
    for k emitted terms, using O(1) auxiliary storage.
    """
    if not denominator:
        raise ConvergentError.zero_denominator
    if max_terms <= 0:
        raise ConvergentError.invalid_budget
    # Magnitudes through 2^63 fit in UInt64, even for Int64.min.
    # After the first signed quotient all remainders are nonnegative.
    var p = UInt64(abs(_Wide(numerator)))
    var q = UInt64(abs(_Wide(denominator)))
    var negative = (numerator < 0) != (denominator < 0)
    var result = List[Convergent](capacity=min(max_terms, 4))
    var state = ConvergentBuilder[width]()
    while q and len(result) < max_terms:
        var digit = p // q
        var remainder = p - digit * q
        if negative:
            # floor(-p/q) = -ceil(p/q). Negate in the unsigned domain.
            if remainder:
                digit += 1
                remainder = q - remainder
            digit = UInt64(0) - digit
            negative = False
        elif digit > UInt64(Int64.max):
            raise ConvergentError.out_of_range
        result.append(state.push(Int64(digit)))
        p = q
        q = remainder
    return result^
