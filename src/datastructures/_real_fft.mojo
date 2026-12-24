"""Forward transform of real samples for periodic cardinal interpolation."""

from std.math import cos, sin, pi, iota
from std.collections import ImmSpan


struct _ComplexBuffer(Movable):
    """Split complex values for independent SIMD butterflies."""

    var real: List[Float64]
    var imag: List[Float64]

    def __init__(out self, n: Int):
        self.real = List[Float64](length=n, fill=0)
        self.imag = List[Float64](length=n, fill=0)

    def reverse_bits(mut self):
        var n = len(self.real)
        var j = 0
        for i in range(1, n):
            # Carry from the most significant end of the reversed index.
            var bit = n >> 1
            while j & bit:
                j ^= bit
                bit >>= 1
            j ^= bit
            if i < j:
                self.real.swap_elements(i, j)
                self.imag.swap_elements(i, j)

    def multiply[w: Int](mut self, b: Self):
        var n = len(self.real)
        var i = 0
        comptime if w > 1:
            var x = self.real.unsafe_ptr()
            var y = self.imag.unsafe_ptr()
            var br = b.real.unsafe_ptr()
            var bi = b.imag.unsafe_ptr()
            while n - i >= w:
                # SAFETY: equal lengths n, disjoint operands, full groups.
                var r = x.unsafe_load[width=w](i)
                var s = y.unsafe_load[width=w](i)
                var u = br.unsafe_load[width=w](i)
                var v = bi.unsafe_load[width=w](i)
                x.unsafe_store[width=w](i, r * u - s * v)
                y.unsafe_store[width=w](i, r * v + s * u)
                i += w
        while i < n:
            var r = self.real[i]
            var s = self.imag[i]
            self.real[i] = r * b.real[i] - s * b.imag[i]
            self.imag[i] = r * b.imag[i] + s * b.real[i]
            i += 1


struct _Twiddles[width: Int](Movable):
    # Stage h occupies [h,2h). Store sin and cos of pi*j/h once
    # per j, including exact quarter turns.
    var _roots: _ComplexBuffer

    def __init__(out self, n: Int):
        self._roots = _ComplexBuffer(n)
        var h = 1
        while h < n:
            var step = Float64(pi) / Float64(h)
            var j = 0
            comptime if Self.width > 1:
                comptime w = Self.width
                var re = self._roots.real.unsafe_ptr()
                var im = self._roots.imag.unsafe_ptr()
                while h - j >= w:
                    # SAFETY: [h+j,h+j+w) lies in [h,2h), 2h<=n.
                    var a = iota[.float64, w](Float64(j)) * step
                    re.unsafe_store[width=w](h + j, cos(a))
                    im.unsafe_store[width=w](h + j, sin(a))
                    j += w
            while j < h:
                self._roots.real[h + j] = cos(Float64(j) * step)
                self._roots.imag[h + j] = sin(Float64(j) * step)
                j += 1
            if h >= 2:
                self._roots.real[h + h // 2] = 0
                self._roots.imag[h + h // 2] = 1
            h *= 2

    def _stage[w: Int, inverse: Bool](self, mut data: _ComplexBuffer, h: Int):
        var x = data.real.unsafe_ptr()
        var y = data.imag.unsafe_ptr()
        var c = self._roots.real.unsafe_ptr()
        var s = self._roots.imag.unsafe_ptr()
        for base in range(0, len(data.real), 2 * h):
            for j in range(0, h, w):
                # SAFETY: w divides h and 2h divides n. Load both full
                # halves before writing, with disjoint immutable roots.
                var left = base + j
                var right = left + h
                var u = x.unsafe_load[width=w](left)
                var v = y.unsafe_load[width=w](left)
                var a = x.unsafe_load[width=w](right)
                var b = y.unsafe_load[width=w](right)
                var co = c.unsafe_load[width=w](h + j)
                var si = s.unsafe_load[width=w](h + j)
                comptime if not inverse:
                    si = -si
                var r = co.fma(a, -si * b)
                var t = co.fma(b, si * a)
                x.unsafe_store[width=w](left, u + r)
                y.unsafe_store[width=w](left, v + t)
                x.unsafe_store[width=w](right, u - r)
                y.unsafe_store[width=w](right, v - t)

    def transform[inverse: Bool](self, mut data: _ComplexBuffer):
        # Both directions are unnormalized. Each stage doubles the
        # transformed prefix length of every bit-reversed block.
        data.reverse_bits()
        var h = 1
        while h < len(data.real):
            if h >= Self.width:
                self._stage[Self.width, inverse](data, h)
            else:
                self._stage[1, inverse](data, h)
            h *= 2


def _real_fft[w: Int](v: ImmSpan[Float64, _]) -> _ComplexBuffer:
    """Return frequencies 0 through floor(n/2), without normalization.

    Precondition 1 <= n <= 2^53, bounded scaled values. Only the
    indicated prefix is meaningful. Work O(n log(1+n)), space O(n).
    """
    comptime assert w in (1, 2, 4, 8), "invalid FFT width"
    var n = len(v)
    if n & (n - 1) == 0:
        var data = _ComplexBuffer(n)
        for i in range(n):
            data.real[i] = v[i]
        _Twiddles[w](n).transform[False](data)
        return data^
    # Bluestein's identity 2jk = j² + k² - (j-k)² turns the transform
    # into a convolution. Pad to keep both signed lag ranges disjoint.
    var m = 1
    while m < 2 * n - 1:
        m *= 2
    var a = _ComplexBuffer(m)
    var b = _ComplexBuffer(m)
    var chirp = _ComplexBuffer(n // 2 + 1)
    var phase = 0
    for j in range(n):
        # j² modulo 2n by odd differences. This avoids overflow and
        # keeps trig arguments within [-pi,pi].
        var k = phase if phase <= n else phase - 2 * n
        var theta = Float64(pi) * (Float64(k) / Float64(n))
        var c = cos(theta)
        var s = sin(theta)
        if k == n:
            s = 0
        if abs(k) * 2 == n:
            c = 0
        a.real[j] = v[j] * c
        a.imag[j] = -v[j] * s
        b.real[j] = c
        b.imag[j] = s
        if j:
            b.real[m - j] = c
            b.imag[m - j] = s
        if j <= n // 2:
            chirp.real[j] = c
            chirp.imag[j] = s
        phase += 2 * j + 1
        if phase >= 2 * n:
            phase -= 2 * n
    var plan = _Twiddles[w](m)
    plan.transform[False](a)
    plan.transform[False](b)
    a.multiply[w](b)
    plan.transform[True](a)
    for j in range(n // 2 + 1):
        var c = chirp.real[j] / Float64(m)
        var s = chirp.imag[j] / Float64(m)
        chirp.real[j] = c * a.real[j] + s * a.imag[j]
        chirp.imag[j] = c * a.imag[j] - s * a.real[j]
    return chirp^
