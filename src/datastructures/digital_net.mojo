"""Fixed-word digital low-discrepancy point sequences."""

from std.bit import count_trailing_zeros, log2_floor, pop_count
from .integer_bounds import bit_field_mask


struct _DigitalNet[dimension: Int, bits: Int](Copyable, Movable):
    var _directions: Array[Array[UInt64, Self.bits], Self.dimension]
    var _point: Array[UInt64, Self.dimension]
    var _index: UInt64
    comptime max_index = bit_field_mask[.uint64, 0, Self.bits]()

    def __init__(
        out self,
        var directions: Array[Array[UInt64, Self.bits], Self.dimension],
    ):
        comptime assert Self.dimension > 0
        comptime assert 1 <= Self.bits <= 64
        self._directions = directions^
        self._point = Array[UInt64, Self.dimension](fill=0)
        self._index = 0

    def index(self) -> UInt64:
        return self._index

    def seek(mut self, index: UInt64) raises:
        if index > Self.max_index:
            raise Error("digital net index exceeds word range")
        self._point = Array[UInt64, Self.dimension](fill=0)
        var gray = index ^ (index >> 1)
        while gray != 0:
            var column = Int(count_trailing_zeros(gray))
            for d in range(Self.dimension):
                self._point[d] ^= self._directions[d][column]
            gray &= gray - 1
        self._index = index

    def next_point(mut self) raises -> Array[UInt64, Self.dimension]:
        if self._index == Self.max_index:
            raise Error("digital net exhausted")
        self._index += 1
        var column = Int(count_trailing_zeros(self._index))
        for d in range(Self.dimension):
            self._point[d] ^= self._directions[d][column]
        return self._point.copy()


trait SobolDirectionPolicy:
    """Direction numerators and primitive binary polynomials for coordinates.

    Coordinate zero uses the van der Corput direction matrix. Policies
    supply a primitive polynomial and odd initial numerators for each
    remaining coordinate, with degree <= word width. Numerators at j
    (zero-based) must be positive, odd, and below 2^(j+1).
    """

    comptime max_dimension: Int

    @staticmethod
    def polynomial(coordinate: Int) -> UInt64:
        ...

    @staticmethod
    def initial(coordinate: Int, column: Int) -> UInt64:
        ...


struct SobolSmallDirections(SobolDirectionPolicy):
    """Three-dimensional standard small Sobol direction parameters."""

    comptime max_dimension = 3

    @staticmethod
    def polynomial(coordinate: Int) -> UInt64:
        return UInt64(3 if coordinate == 1 else 7)

    @staticmethod
    def initial(coordinate: Int, column: Int) -> UInt64:
        return UInt64(3 if coordinate == 2 and column == 1 else 1)


struct SobolSequence[
    dimension: Int,
    bits: Int = 64,
    P: SobolDirectionPolicy = SobolSmallDirections,
](Copyable, Movable):
    """Sobol points as integer coordinates in [0,2^bits), starting at index 1.

    Normalize by 2^bits for unit-cube coordinates when needed. Points are
    owned snapshots. Policy promises primitive polynomials, with structural
    checks during construction. State copies are independent.
    """

    var _net: _DigitalNet[Self.dimension, Self.bits]
    comptime max_index = bit_field_mask[.uint64, 0, Self.bits]()

    def __init__(out self) raises:
        """Construct fixed direction matrix in O(d*w^2) time, O(d*w) space."""
        comptime assert 0 < Self.dimension <= Self.P.max_dimension
        comptime assert 1 <= Self.bits <= 64
        var directions = Array[Array[UInt64, Self.bits], Self.dimension](
            fill=Array[UInt64, Self.bits](fill=0)
        )
        for j in range(Self.bits):
            directions[0][j] = UInt64(1) << UInt64(Self.bits - j - 1)
        for d in range(1, Self.dimension):
            var polynomial = Self.P.polynomial(d)
            if polynomial < 3 or polynomial & 1 == 0:
                raise Error("invalid Sobol polynomial")
            var degree = Int(log2_floor(polynomial))
            if degree > Self.bits:
                raise Error("Sobol polynomial degree exceeds word width")
            for j in range(degree):
                var numerator = Self.P.initial(d, j)
                if numerator & 1 == 0 or numerator >> UInt64(j + 1) != 0:
                    raise Error("invalid Sobol direction numerator")
                directions[d][j] = numerator << UInt64(Self.bits - j - 1)
            for j in range(degree, Self.bits):
                var value = directions[d][j - degree] ^ (
                    directions[d][j - degree] >> UInt64(degree)
                )
                for k in range(1, degree):
                    if (polynomial >> UInt64(degree - k)) & 1:
                        value ^= directions[d][j - k]
                directions[d][j] = value
        self._net = _DigitalNet[Self.dimension, Self.bits](directions^)

    def index(self) -> UInt64:
        """Return last emitted index (zero before first point). O(1)."""
        return self._net.index()

    def next_point(mut self) raises -> Array[UInt64, Self.dimension]:
        """Advance and return owned point in O(d) time. Fail unchanged at end.
        """
        return self._net.next_point()

    def seek(mut self, index: UInt64) raises:
        """Position after index. Zero restarts; next point is index+1.

        O(d*w) worst case, constant extra scratch; invalid index fails unchanged.
        """
        self._net.seek(index)


def _binary_remainder(var numerator: UInt64, denominator: UInt64) -> UInt64:
    var degree = Int(log2_floor(denominator))
    while numerator != 0:
        var highest = Int(log2_floor(numerator))
        if highest < degree:
            break
        numerator ^= denominator << UInt64(highest - degree)
    return numerator


def _binary_irreducible(polynomial: UInt64) -> Bool:
    var degree = Int(log2_floor(polynomial))
    if degree == 1:
        return True
    if polynomial & 1 == 0:
        return False
    var limit = UInt64(1) << UInt64(degree // 2 + 1)
    for divisor in range(3, Int(limit), 2):
        if _binary_remainder(polynomial, UInt64(divisor)) == 0:
            return False
    return True


comptime _Polynomial = SIMD[DType.uint128, 1]


def _binary_multiply(left: _Polynomial, var right: UInt64) -> _Polynomial:
    var result = _Polynomial(0)
    var term = left
    while right != 0:
        if right & 1:
            result ^= term
        term <<= 1
        right >>= 1
    return result


def _niederreiter_directions[
    bits: Int
](polynomial: UInt64) -> Array[UInt64, bits]:
    var degree = Int(log2_floor(polynomial))
    var result = Array[UInt64, bits](fill=0)
    var power = _Polynomial(1)
    var row = 0
    var old_degree = 0
    while row < bits:
        power = _binary_multiply(power, polynomial)
        var new_degree = old_degree + degree
        var coefficients = ((_Polynomial(1) << _Polynomial(new_degree)) - 1) ^ (
            (_Polynomial(1) << _Polynomial(old_degree)) - 1
        )
        for r in range(new_degree, bits + degree - 1):
            var term = (coefficients >> _Polynomial(r - new_degree)) & power
            term &= (_Polynomial(1) << _Polynomial(new_degree)) - 1
            var parity = (
                pop_count(UInt64(term)) + pop_count(UInt64(term >> 64))
            ) & 1
            coefficients |= _Polynomial(parity) << _Polynomial(r)
        var rows = min(degree, bits - row)
        for u in range(rows):
            var bit = UInt64(1) << UInt64(bits - row - u - 1)
            for column in range(bits):
                if (coefficients >> _Polynomial(column + u)) & 1:
                    result[column] |= bit
        row += rows
        old_degree = new_degree
    return result^


struct NiederreiterSequence[dimension: Int, bits: Int = 64](Copyable, Movable):
    """Base-two Niederreiter points with generated irreducible polynomials.

    Directions follow the unrestricted V coefficients of Bratley, Fox and
    Niederreiter. Integer point coordinates have scale 2^bits; initial zero
    point is skipped. Independent copies and owned point snapshots.
    """

    var _net: _DigitalNet[Self.dimension, Self.bits]
    comptime max_index = bit_field_mask[.uint64, 0, Self.bits]()

    def __init__(out self):
        """Build direction matrix, O(d*w^2) word work plus polynomial search.

        Support 1..64 dimensions and widths 1..64 (up to 8-degree polynomials).
        Fixed O(d*w) stored words and O(w) scratch.
        """
        comptime assert 1 <= Self.dimension <= 64
        comptime assert 1 <= Self.bits <= 64
        var directions = Array[Array[UInt64, Self.bits], Self.dimension](
            fill=Array[UInt64, Self.bits](fill=0)
        )
        var polynomial = UInt64(2)
        for d in range(Self.dimension):
            while not _binary_irreducible(polynomial):
                polynomial += 1
            directions[d] = _niederreiter_directions[Self.bits](polynomial)
            polynomial += 1
        self._net = _DigitalNet[Self.dimension, Self.bits](directions^)

    def index(self) -> UInt64:
        """Return last emitted index in O(1)."""
        return self._net.index()

    def next_point(mut self) raises -> Array[UInt64, Self.dimension]:
        """Advance and return owned point in O(d); fail unchanged at end."""
        return self._net.next_point()

    def seek(mut self, index: UInt64) raises:
        """Position after index; zero restarts. O(d*w) time, constant scratch.
        """
        self._net.seek(index)
