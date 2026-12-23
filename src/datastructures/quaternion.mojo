"""Finite binary64 quaternion values and checked Hamilton arithmetic."""

from std.math import isfinite, sqrt, frexp, ldexp, floor, sin, cos, asin
from .fixed_vector import VectorRead
from ._exact_products import _Bins, _Factor, _add_product, _round_products


def _four_products[
    s0: Int, s1: Int, s2: Int, s3: Int
](
    a0: _Factor,
    b0: _Factor,
    a1: _Factor,
    b1: _Factor,
    a2: _Factor,
    b2: _Factor,
    a3: _Factor,
    b3: _Factor,
) -> Float64:
    var bins = _Bins(fill=0)
    _add_product(bins, a0, b0, s0)
    _add_product(bins, a1, b1, s1)
    _add_product(bins, a2, b2, s2)
    _add_product(bins, a3, b3, s3)
    return _round_products(bins)


struct Quaternion(ImplicitlyCopyable):
    """Four owned finite binary64 components in real-first (w,x,y,z) order.

    Construction and checked operations reject nonfinite results. Keep public
    components finite when modifying them; operations validate their inputs.
    Copy and storage are constant size. Zero is a valid algebraic value.
    """

    var w: Float64
    var x: Float64
    var y: Float64
    var z: Float64

    def __init__(
        out self, w: Float64, x: Float64, y: Float64, z: Float64
    ) raises:
        """Construct from four finite values in O(1)."""
        if not (isfinite(w) and isfinite(x) and isfinite(y) and isfinite(z)):
            raise Error("nonfinite quaternion component")
        self.w = w
        self.x = x
        self.y = y
        self.z = z

    def _checked_scale(self) raises -> Float64:
        if not (
            isfinite(self.w)
            and isfinite(self.x)
            and isfinite(self.y)
            and isfinite(self.z)
        ):
            raise Error("nonfinite quaternion component")
        return max(max(abs(self.w), abs(self.x)), max(abs(self.y), abs(self.z)))

    def conjugate(self) raises -> Self:
        """Return the conjugate, with vector part negated, in O(1)."""
        return Self(self.w, -self.x, -self.y, -self.z)

    def _exact_lattice(self, scale: Float64) -> Bool:
        var parts = frexp(scale)
        var exponent = Int(parts[1])
        # Keep every possible nonzero product normal and every four-term sum
        # finite. Each lattice-scaled component must fit 25 significant bits.
        if exponent < -480 or exponent > 480:
            return False
        var factor = ldexp(Float64(1), Int32(25 - exponent))
        var values: Array[Float64, 4] = [self.w, self.x, self.y, self.z]
        for value in values:
            var scaled = value * factor
            if (value != 0 and scaled == 0) or scaled != floor(scaled):
                return False
        return True

    def _direct_product(self, other: Self) raises -> Self:
        var w = (
            self.w * other.w
            - self.x * other.x
            - self.y * other.y
            - self.z * other.z
        )
        var x = (
            self.w * other.x
            + self.x * other.w
            + self.y * other.z
            - self.z * other.y
        )
        var y = (
            self.w * other.y
            - self.x * other.z
            + self.y * other.w
            + self.z * other.x
        )
        var z = (
            self.w * other.z
            + self.x * other.y
            - self.y * other.x
            + self.z * other.w
        )
        return Self(
            w if w != 0 else 0,
            x if x != 0 else 0,
            y if y != 0 else 0,
            z if z != 0 else 0,
        )

    def hamilton_product(self, other: Self) raises -> Self:
        """Return self*other in Hamilton order, each coordinate rounded once.

        Use the library's exact binary64 product accumulator, avoiding
        intermediate overflow/cancellation loss. Reject nonfinite inputs or
        rounded output overflow. O(1) work and fixed-size scratch.
        """
        var left_scale = self._checked_scale()
        var right_scale = other._checked_scale()
        if left_scale == 0 or right_scale == 0:
            return Self(0, 0, 0, 0)
        if self._exact_lattice(left_scale) and other._exact_lattice(
            right_scale
        ):
            return self._direct_product(other)
        var a: Array[_Factor, 4] = [
            _Factor(self.w),
            _Factor(self.x),
            _Factor(self.y),
            _Factor(self.z),
        ]
        var b: Array[_Factor, 4] = [
            _Factor(other.w),
            _Factor(other.x),
            _Factor(other.y),
            _Factor(other.z),
        ]
        return Self(
            _four_products[1, -1, -1, -1](
                a[0], b[0], a[1], b[1], a[2], b[2], a[3], b[3]
            ),
            _four_products[1, 1, 1, -1](
                a[0], b[1], a[1], b[0], a[2], b[3], a[3], b[2]
            ),
            _four_products[1, -1, 1, 1](
                a[0], b[2], a[1], b[3], a[2], b[0], a[3], b[1]
            ),
            _four_products[1, 1, -1, 1](
                a[0], b[3], a[1], b[2], a[2], b[1], a[3], b[0]
            ),
        )

    def _scaled(self) raises -> Tuple[Self, Float64, Float64]:
        var scale = self._checked_scale()
        if scale == 0:
            raise Error("zero quaternion magnitude")
        var q = Self(
            self.w / scale, self.x / scale, self.y / scale, self.z / scale
        )
        var squared = q.w * q.w + q.x * q.x + q.y * q.y + q.z * q.z
        return q, scale, squared

    def normalized(self) raises -> Self:
        """Return the unit quaternion, rejecting zero/nonfinite inputs.

        Scale first to avoid norm overflow. O(1) work and fixed scratch.
        """
        var (q, _, squared) = self._scaled()
        var norm = sqrt(squared)
        return Self(q.w / norm, q.x / norm, q.y / norm, q.z / norm)

    def inverse(self) raises -> Self:
        """Return conjugate(self)/norm(self)^2 with scaled arithmetic.

        Reject zero/nonfinite inputs or nonfinite result. Underflow rounds
        according to binary64. O(1) work and fixed scratch, no input mutation.
        """
        var (q, scale, squared) = self._scaled()
        return Self(
            (q.w / squared) / scale,
            (-q.x / squared) / scale,
            (-q.y / squared) / scale,
            (-q.z / squared) / scale,
        )


def rotation_quaternion[
    A: VectorRead
](axis: A, angle: Float64) raises -> Quaternion:
    """Return a right-handed unit rotation quaternion from axis and radians.

    Require a three-coordinate Float64 axis at compile time. Reject zero or
    nonfinite axes and nonfinite angle. Scale the axis before normalization.
    O(1) reads and arithmetic, fixed storage, no mutation or retained refs.
    """
    comptime assert A.dimension == 3 and A.Element == Float64
    var x = rebind[Float64](axis.read(0))
    var y = rebind[Float64](axis.read(1))
    var z = rebind[Float64](axis.read(2))
    if not (isfinite(x) and isfinite(y) and isfinite(z) and isfinite(angle)):
        raise Error("nonfinite axis-angle coordinate")
    var scale = max(abs(x), max(abs(y), abs(z)))
    if scale == 0:
        raise Error("zero rotation axis")
    x /= scale
    y /= scale
    z /= scale
    var norm = sqrt(x * x + y * y + z * z)
    var half = angle * 0.5
    var s = sin(half)
    return Quaternion(cos(half), s * (x / norm), s * (y / norm), s * (z / norm))


def rotate_vector[
    V: VectorRead
](rotation: Quaternion, vector: V) raises -> Array[Float64, 3]:
    """Apply the right-handed rotation represented by a nonzero quaternion.

    Normalize using scaled arithmetic. Require a three-coordinate Float64
    vector, finite coordinates, and finite result. Evaluate each row of
    the rotation matrix with exact binary64 product accumulation.
    O(1) reads and work, fixed scratch, no input mutation or retained refs.
    """
    comptime assert V.dimension == 3 and V.Element == Float64
    var q = rotation.normalized()
    var a = rebind[Float64](vector.read(0))
    var b = rebind[Float64](vector.read(1))
    var c = rebind[Float64](vector.read(2))
    if not (isfinite(a) and isfinite(b) and isfinite(c)):
        raise Error("nonfinite rotated vector coordinate")
    var xx = q.x * q.x
    var yy = q.y * q.y
    var zz = q.z * q.z
    var xy = q.x * q.y
    var xz = q.x * q.z
    var yz = q.y * q.z
    var wx = q.w * q.x
    var wy = q.w * q.y
    var wz = q.w * q.z
    var u = _Factor(a)
    var v = _Factor(b)
    var w = _Factor(c)
    var zero = _Factor(0)
    var x = _four_products[1, 1, 1, 1](
        _Factor(1 - 2 * (yy + zz)),
        u,
        _Factor(2 * (xy - wz)),
        v,
        _Factor(2 * (xz + wy)),
        w,
        zero,
        zero,
    )
    var y = _four_products[1, 1, 1, 1](
        _Factor(2 * (xy + wz)),
        u,
        _Factor(1 - 2 * (xx + zz)),
        v,
        _Factor(2 * (yz - wx)),
        w,
        zero,
        zero,
    )
    var z = _four_products[1, 1, 1, 1](
        _Factor(2 * (xz - wy)),
        u,
        _Factor(2 * (yz + wx)),
        v,
        _Factor(1 - 2 * (xx + yy)),
        w,
        zero,
        zero,
    )
    if not (isfinite(x) and isfinite(y) and isfinite(z)):
        raise Error("rotation result overflow")
    return [x, y, z]


def _rotation_sinc(x: Float64) -> Float64:
    if abs(x) < 1e-4:
        var square = x * x
        return 1 - square / 6 + square * square / 120
    return sin(x) / x


def slerp_shortest(
    a: Quaternion, b: Quaternion, t: Float64
) raises -> Quaternion:
    """Interpolate normalized rotations along the shortest quaternion arc.

    Require nonzero finite quaternions and finite t in [0,1]. Return the
    sign-adjusted second orientation when t=1. A zero dot product keeps the
    supplied second sign. O(1) work and fixed storage, no mutation.
    """
    if not isfinite(t) or t < 0 or t > 1:
        raise Error("rotation interpolation parameter outside [0,1]")
    var q = a.normalized()
    var r = b.normalized()
    # For normalized inputs every component has magnitude at most one.
    # Four product roundings and three additions have absolute error below
    # 2^-48, so only near-orthogonal cases require the exact sign oracle.
    var dot = q.w * r.w + q.x * r.x + q.y * r.y + q.z * r.z
    if abs(dot) <= 3.552713678800501e-15:
        dot = _four_products[1, 1, 1, 1](
            _Factor(q.w),
            _Factor(r.w),
            _Factor(q.x),
            _Factor(r.x),
            _Factor(q.y),
            _Factor(r.y),
            _Factor(q.z),
            _Factor(r.z),
        )
    if dot < 0:
        r = Quaternion(-r.w, -r.x, -r.y, -r.z)
    if t == 0:
        return q
    if t == 1:
        return r
    var dw = q.w - r.w
    var dx = q.x - r.x
    var dy = q.y - r.y
    var dz = q.z - r.z
    var scale = max(max(abs(dw), abs(dx)), max(abs(dy), abs(dz)))
    if scale == 0:
        return q
    dw /= scale
    dx /= scale
    dy /= scale
    dz /= scale
    var theta = 2 * asin(
        min(
            Float64(1),
            scale * sqrt(dw * dw + dx * dx + dy * dy + dz * dz) * 0.5,
        )
    )
    var base = _rotation_sinc(theta)
    var left = (1 - t) * _rotation_sinc((1 - t) * theta) / base
    var right = t * _rotation_sinc(t * theta) / base
    return Quaternion(
        left * q.w + right * r.w,
        left * q.x + right * r.x,
        left * q.y + right * r.y,
        left * q.z + right * r.z,
    ).normalized()
