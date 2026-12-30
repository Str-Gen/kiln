"""Evaluate checked forward Hessians of scalar expressions at many points."""

from std.collections import Array, ImmSpan
from std.math import iota
from std.sys import size_of
from ._differentiation import DifferentiationError, _check_input
from .mixed_jet import MixedJet


struct JetPoint[dimension: Int, width: Int = 1](Copyable, Movable):
    """Own d finite coordinates per lane. Seed only requested coordinates."""

    comptime Jet = MixedJet[Self.dimension, Self.width]
    var _values: Self.Jet.Gradient

    def __init__(
        out self, values: Self.Jet.Gradient
    ) raises DifferentiationError:
        """Validate all coordinates and copy in O(d) time and space."""
        comptime assert (
            1 <= Self.dimension <= 16
        ), "JetPoint dimension must be in [1,16]"
        for i in range(Self.dimension):
            _check_input(values[i])
        self._values = values.copy()

    def __getitem__(self, axis: Int) raises DifferentiationError -> Self.Jet:
        """Seed coordinate 0 <= axis < d in O(d²) time and owned space."""
        Self.Jet._axis(axis)
        return Self.Jet.variable(self._values[axis], axis)


trait HessianFunction:
    """A pure scalar expression on 1 to 16 independent coordinates.

    Evaluate identically for widths 1, 2, 4 and 8 without lane interactions.
    A failing group may be evaluated again at width one in input order.
    """

    comptime dimension: Int

    @staticmethod
    def evaluate[
        width: Int
    ](
        point: JetPoint[Self.dimension, width]
    ) raises DifferentiationError -> MixedJet[Self.dimension, width]:
        ...


def hessian_at[
    F: HessianFunction, width: Int = 1
](
    values: Array[SIMD[.float64, width], F.dimension]
) raises DifferentiationError -> MixedJet[F.dimension, width]:
    """Evaluate F once on finite input, returning an independent jet.

    Each lane is a separate point. Borrow d coordinate vectors unchanged.
    Take O(d) preparation and O(d²) output space plus expression costs.
    Errors propagate, including failures of individual lanes.
    """
    return F.evaluate(JetPoint[F.dimension, width](values))


def _rows[
    F: HessianFunction, width: Int
](
    data: ImmSpan[Float64, _], start: Int
) raises DifferentiationError -> MixedJet[F.dimension, width]:
    comptime V = SIMD[.float64, width]
    var point = Array[V, F.dimension](fill=V(0))
    comptime if width == 1:
        for j in range(F.dimension):
            point[j] = data[start + j]
    else:
        var offsets = iota[.int, width](0) * F.dimension
        for j in range(F.dimension):
            # SAFETY: the caller checked a complete row group. Each lane
            # reads column j of one of those rows and needs scalar alignment.
            point[j] = data.unsafe_ptr().unsafe_gather[width=width](
                offsets + start + j
            )
    return hessian_at[F, width](point)


def hessian_batch[
    F: HessianFunction, width: Int = 1
](data: ImmSpan[Float64, _]) raises DifferentiationError -> List[
    MixedJet[F.dimension]
]:
    """Evaluate F on complete row-major points and own the jets in row order.

    Require d columns, finite coordinates and representable output storage.
    Use width 1, 2, 4 or 8, narrowing for tails. Empty input returns no jets.
    Borrow without mutation. Discard all results on failure. For n rows take O(1+nd²)
    work, O(nd²) output and O(d²) scratch at fixed width, plus F costs.
    """
    comptime d = F.dimension
    comptime assert 1 <= d <= 16, "Hessian dimension must be in [1,16]"
    comptime assert width in (1, 2, 4, 8), "Hessian width must be 1, 2, 4 or 8"
    if len(data) % d:
        raise DifferentiationError.invalid_shape()
    var n = len(data) // d
    if n > Int.max // size_of[MixedJet[d]]():
        raise DifferentiationError.invalid_shape()
    var outp = List[MixedJet[d]](capacity=n)
    var i = 0
    # Consume the binary expansion of the tail without padding or
    # evaluating the expression on inactive coordinates.
    comptime for group in [8, 4, 2]:
        comptime if group <= width:
            while n - i >= group:
                try:
                    var lanes = _rows[F, group](data, i * d)
                    for k in range(group):
                        outp.append(lanes._lane(k))
                except err:
                    # A later row may fail at an earlier expression node.
                    # Preserve the first scalar failure for a pure expression.
                    for k in range(group):
                        _ = _rows[F, 1](data, (i + k) * d)
                    raise err
                i += group
    while i < n:
        outp.append(_rows[F, 1](data, i * d))
        i += 1
    return outp^
