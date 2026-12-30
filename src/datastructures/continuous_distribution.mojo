"""Shared finite-domain checks and batches for continuous probability laws."""

from std.collections import ImmSpan
from std.math import isfinite
from std.sys import size_of
from ._probability import _load_tail


enum DistributionError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid distribution parameters or query."""

    case invalid_location
    case invalid_scale
    case nonfinite_argument
    case invalid_trials
    case invalid_probability
    case invalid_rate
    case empty_sample
    case invalid_rank
    case invalid_shape
    case convergence_failure
    case result_too_large
    case invalid_bounds
    case invalid_mode
    case invalid_degrees
    case invalid_noncentrality
    case invalid_weights
    case invalid_concentration
    case length_mismatch


def _check_shape(a: Float64) raises DistributionError:
    if not isfinite(a) or a <= 0:
        raise DistributionError.invalid_shape


def _check_scale(b: Float64) raises DistributionError:
    if not isfinite(b) or b <= 0:
        raise DistributionError.invalid_scale


def _law_width[w: Int]():
    comptime assert w in (1, 2, 4, 8), "invalid distribution width"


def _observations[w: Int](x: SIMD[.float64, w]) raises DistributionError:
    if not isfinite(x).reduce_and():
        raise DistributionError.nonfinite_argument


def _probabilities[w: Int](p: SIMD[.float64, w]) raises DistributionError:
    if not (p.ge(0) & p.le(1) & isfinite(p)).reduce_and():
        raise DistributionError.invalid_probability


trait ContinuousDistribution:
    """Supply three pure, lane-independent kernels for one checked law.

    The scalar and batch methods below validate observations and
    probabilities before calling the kernels. The last group may repeat
    a live lane. Implement widths 1, 2, 4 and 8. Supply both tails
    directly in the region where they are small. Follow the distribution's
    support limits at p=0 and p=1. Never retain or mutate an argument.
    Kernel costs determine the cost of each scalar query. Batches do
    O(1+n) additional work and own their output lists.
    """

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        """Kernel for finite x. Include the documented support boundaries."""
        ...

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        """Kernel for finite x. Return lower and upper probabilities."""
        ...

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        """Invert the selected tail for finite probabilities in [0,1]."""
        ...

    def pdf(self, x: Float64) raises DistributionError -> Float64:
        """Return the density at finite x with one scalar kernel call."""
        _observations[1](x)
        return self.density_lanes[1](x)

    def tails(
        self, x: Float64
    ) raises DistributionError -> Tuple[Float64, Float64]:
        """Return P(X <= x) and P(X > x) at finite x in one scalar call."""
        _observations[1](x)
        return self.tail_lanes[1](x)

    def cdf(self, x: Float64) raises DistributionError -> Float64:
        """Return P(X <= x) for finite x with one tail call."""
        return self.tails(x)[0]

    def survival(self, x: Float64) raises DistributionError -> Float64:
        """Return P(X > x) for finite x with one tail call."""
        return self.tails(x)[1]

    def quantile(self, p: Float64) raises DistributionError -> Float64:
        """Invert the CDF for finite p in [0,1] with one scalar call."""
        _probabilities[1](p)
        return self.quantile_lanes[1, False](p)

    def inverse_survival(self, q: Float64) raises DistributionError -> Float64:
        """Invert the upper tail directly for finite q in [0,1]."""
        _probabilities[1](q)
        return self.quantile_lanes[1, True](q)

    def pdf_many[
        width: Int = 1
    ](self, x: ImmSpan[Float64, _]) raises DistributionError -> List[Float64]:
        """Borrow finite points in order and own n densities, empty for n=0.

        Use at most ceil(n/width) kernel calls and O(width) extra space.
        """
        _law_width[width]()
        var result = List[Float64](capacity=len(x))
        for i in range(0, len(x), width):
            var a = _load_tail[width](x, i)
            _observations[width](a)
            var y = self.density_lanes[width](a)
            for j in range(min(width, len(x) - i)):
                result.append(y[j])
        return result^

    def tails_many[
        width: Int = 1
    ](self, x: ImmSpan[Float64, _]) raises DistributionError -> List[
        Tuple[Float64, Float64]
    ]:
        """Borrow finite points and own n ordered pairs, empty for n=0.

        Check result size first. Use ceil(n/width) kernel calls on
        success and O(width) extra space.
        """
        _law_width[width]()
        comptime Pair = Tuple[Float64, Float64]
        if len(x) > Int.max // size_of[Pair]():
            raise DistributionError.result_too_large
        var result = List[Pair](capacity=len(x))
        for i in range(0, len(x), width):
            var a = _load_tail[width](x, i)
            _observations[width](a)
            var (lo, hi) = self.tail_lanes[width](a)
            for j in range(min(width, len(x) - i)):
                result.append((lo[j], hi[j]))
        return result^

    def quantile_many[
        width: Int = 1, upper: Bool = False
    ](self, p: ImmSpan[Float64, _]) raises DistributionError -> List[Float64]:
        """Borrow probabilities in [0,1]. Own n quantiles, empty for n=0.

        Use the upper tail when requested. Use at most ceil(n/width)
        kernel calls and O(width) extra space.
        """
        _law_width[width]()
        var result = List[Float64](capacity=len(p))
        for i in range(0, len(p), width):
            var a = _load_tail[width](p, i)
            _probabilities[width](a)
            var y = self.quantile_lanes[width, upper](a)
            for j in range(min(width, len(p) - i)):
                result.append(y[j])
        return result^
