"""Owned first-order reverse-mode tape with no global recording state."""
from std.collections import ImmSpan
from std.math import exp as _exp
from std.math import sqrt as _sqrt
from std.math import log as _log
from std.math import sin as _sin
from std.math import cos as _cos
from ._differentiation import DifferentiationError, _check_input, _checked


trait UnaryDerivative:
    """Supply a unary primitive on independent finite lanes.

    Return its value and local derivative at each input. A primitive
    must reject points outside its differentiable domain. Keep the
    operation pure, with identical semantics across widths.
    """

    @staticmethod
    def evaluate[
        width: Int
    ](x: SIMD[.float64, width]) raises DifferentiationError -> Tuple[
        SIMD[.float64, width], SIMD[.float64, width]
    ]:
        ...


@fieldwise_init
struct _Node[width: Int](ImplicitlyCopyable):
    var value: SIMD[.float64, Self.width]
    var left: Int
    var right: Int
    var dl: SIMD[.float64, Self.width]
    var dr: SIMD[.float64, Self.width]


struct GradientTape[width: Int = 1](Movable, Sized):
    """Record an acyclic expression at one point per Float64 lane.

    Width is 1, 2, 4 or 8. Append operations require live indices on
    this tape and return the new index. All indices are zero-based
    positions. Appending preserves indices, even on storage growth.
    A failed operation leaves earlier nodes intact. Reject invalid
    indices, nonfinite inputs, values and local partial derivatives.
    A lane failure rejects the entire operation. Underflow follows
    Float64. At fixed width, recording uses amortized O(1) work per
    node plus user arithmetic. Retain O(peak nodes + 1) space.
    """

    comptime Vector = SIMD[.float64, Self.width]
    comptime Node = _Node[Self.width]
    var _nodes: List[Self.Node]

    def __init__(out self):
        """Create an empty tape in O(1)."""
        comptime assert Self.width in (
            1,
            2,
            4,
            8,
        ), "differentiation width must be 1, 2, 4 or 8"
        self._nodes = List[Self.Node]()

    def __len__(self) -> Int:
        """Return the number of live nodes in O(1), suitable for rewind."""
        return len(self._nodes)

    def rewind(mut self, count: Int) raises DifferentiationError:
        """Retain a prefix in O(removed nodes + 1), keeping capacity.

        Require 0 <= count <= len(self). Invalidate every removed
        index. Future appends may reuse the same integer positions.
        Previously returned gradients remain owned snapshots.
        """
        if count < 0 or count > len(self):
            raise DifferentiationError.invalid_node(count)
        self._nodes.shrink(count)

    @inline(.always)
    def _validate(self, i: Int) raises DifferentiationError:
        if i < 0 or i >= len(self):
            raise DifferentiationError.invalid_node(i)

    @inline(.always)
    def value(self, i: Int) raises DifferentiationError -> Self.Vector:
        """Copy the recorded value at a live position in O(1)."""
        self._validate(i)
        return self._nodes[i].value

    def _record(
        mut self,
        value: Self.Vector,
        left: Int,
        dl: Self.Vector,
        right: Int = -1,
        dr: Self.Vector = Self.Vector(0),
    ) raises DifferentiationError -> Int:
        var index = len(self)
        self._nodes.append(
            Self.Node(_checked(value), left, right, _checked(dl), _checked(dr))
        )
        return index

    def variable(mut self, x: Self.Vector) raises DifferentiationError -> Int:
        """Append a finite independent input or constant. Return its index."""
        _check_input(x)
        return self._record(x, -1, Self.Vector(0))

    def add(mut self, a: Int, b: Int) raises DifferentiationError -> Int:
        """Append a + b at two live nodes, allowing equal indices."""
        var y = self.value(a) + self.value(b)
        return self._record(y, a, Self.Vector(1), b, Self.Vector(1))

    def sub(mut self, a: Int, b: Int) raises DifferentiationError -> Int:
        """Append a - b at two live nodes, allowing equal indices."""
        var y = self.value(a) - self.value(b)
        return self._record(y, a, Self.Vector(1), b, Self.Vector(-1))

    def mul(mut self, a: Int, b: Int) raises DifferentiationError -> Int:
        """Append a * b at two live nodes, retaining both edges on a square."""
        var x = self.value(a)
        var y = self.value(b)
        return self._record(x * y, a, y, b, x)

    def div(mut self, a: Int, b: Int) raises DifferentiationError -> Int:
        """Append a / b. Require nonzero denominator in each lane."""
        var x = self.value(a)
        var y = self.value(b)
        if y.eq(0).reduce_or():
            raise DifferentiationError.domain_error()
        var z = x / y
        # Avoid y*y overflow when the partial is still representable.
        return self._record(z, a, Self.Vector(1) / y, b, -z / y)

    def neg(mut self, a: Int) raises DifferentiationError -> Int:
        """Append -a for a live node."""
        var y = -self.value(a)
        return self._record(y, a, Self.Vector(-1))

    def exp(mut self, a: Int) raises DifferentiationError -> Int:
        """Append exp(a) for a live node."""
        var y = _exp(self.value(a))
        return self._record(y, a, y)

    def log(mut self, a: Int) raises DifferentiationError -> Int:
        """Append natural log(a), requiring positive values."""
        var x = self.value(a)
        if x.le(0).reduce_or():
            raise DifferentiationError.domain_error()
        return self._record(_log(x), a, Self.Vector(1) / x)

    def sqrt(mut self, a: Int) raises DifferentiationError -> Int:
        """Append sqrt(a), requiring strictly positive values."""
        var x = self.value(a)
        if x.le(0).reduce_or():
            raise DifferentiationError.domain_error()
        var y = _sqrt(x)
        return self._record(y, a, Self.Vector(0.5) / y)

    def sin(mut self, a: Int) raises DifferentiationError -> Int:
        """Append sin(a) at a live node in radians."""
        var x = self.value(a)
        return self._record(_sin(x), a, _cos(x))

    def cos(mut self, a: Int) raises DifferentiationError -> Int:
        """Append cos(a) at a live node in radians."""
        var x = self.value(a)
        return self._record(_cos(x), a, -_sin(x))

    def unary[
        Rule: UnaryDerivative
    ](mut self, a: Int) raises DifferentiationError -> Int:
        """Evaluate Rule once at a live node, then append its value and slope.
        """
        var value, partial = Rule.evaluate(self.value(a))
        return self._record(value, a, partial)

    def _reverse(self, mut adj: List[Self.Vector]) raises DifferentiationError:
        for i in range(len(self) - 1, -1, -1):
            ref node = self._nodes[i]
            var weight = adj[i]
            if node.left >= 0:
                adj[node.left] = _checked(adj[node.left] + weight * node.dl)
            if node.right >= 0:
                adj[node.right] = _checked(adj[node.right] + weight * node.dr)

    def gradient(
        self, output: Int
    ) raises DifferentiationError -> List[Self.Vector]:
        """Seed a live output with one. Return owned adjoints of all nodes.

        For n nodes use O(n) work and output with O(1) extra space.
        Unrelated nodes receive zero. Repeated sweeps are independent.
        Reject nonfinite accumulation without changing the tape.
        """
        self._validate(output)
        var adj = List[Self.Vector](length=len(self), fill=Self.Vector(0))
        adj[output] = Self.Vector(1)
        self._reverse(adj)
        return adj^

    def vjp(
        self, outputs: ImmSpan[Int, _], seeds: ImmSpan[Self.Vector, _]
    ) raises DifferentiationError -> List[Self.Vector]:
        """Compute a vector-Jacobian product from k live output indices.

        Require one finite seed per output. Add repeated seeds in input
        order. Empty seeds give all zeros. Return a fresh adjoint for
        each node. Borrow both spans and tape without mutation. For n
        nodes use O(n+k+1) work, O(n) output and O(1) scratch. Reject
        nonfinite accumulation and out-of-range indices.
        """
        if len(outputs) != len(seeds):
            raise DifferentiationError.invalid_shape()
        var adj = List[Self.Vector](length=len(self), fill=Self.Vector(0))
        for i in range(len(outputs)):
            var j = outputs[i]
            self._validate(j)
            _check_input(seeds[i])
            adj[j] = _checked(adj[j] + seeds[i])
        self._reverse(adj)
        return adj^
