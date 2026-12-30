"""Shared Fourier kernels and one-shot real sample transforms."""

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
        if n < 2:
            return
        self._roots.real[1] = 1
        if n == 2:
            return
        # The second quadrant is the first rotated by pi/2.
        # Earlier stages use every other point of the following
        # stage. Only n/4 sine and cosine arguments are needed.
        var h = n // 2
        var mid = h // 2
        var step = Float64(pi) / Float64(h)
        var j = 0
        comptime if Self.width > 1:
            comptime w = Self.width
            var re = self._roots.real.unsafe_ptr()
            var im = self._roots.imag.unsafe_ptr()
            while mid - j >= w:
                # SAFETY: both full groups are in [h,n) and disjoint.
                var a = iota[.float64, w](Float64(j)) * step
                var c = cos(a)
                var s = sin(a)
                re.unsafe_store[width=w](h + j, c)
                im.unsafe_store[width=w](h + j, s)
                re.unsafe_store[width=w](h + j + mid, -s)
                im.unsafe_store[width=w](h + j + mid, c)
                j += w
        while j < mid:
            var c = cos(Float64(j) * step)
            var s = sin(Float64(j) * step)
            self._roots.real[h + j] = c
            self._roots.imag[h + j] = s
            self._roots.real[h + j + mid] = -s
            self._roots.imag[h + j + mid] = c
            j += 1
        while h > 2:
            h //= 2
            for k in range(h, 2 * h):
                self._roots.real[k] = self._roots.real[2 * k]
                self._roots.imag[k] = self._roots.imag[2 * k]

    def _stage[
        w: Int, inverse: Bool, split: Bool = False
    ](self, mut data: _ComplexBuffer, h: Int):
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
                comptime if split:
                    var r = u - a
                    var t = v - b
                    x.unsafe_store[width=w](left, u + a)
                    y.unsafe_store[width=w](left, v + b)
                    x.unsafe_store[width=w](right, co.fma(r, -si * t))
                    y.unsafe_store[width=w](right, co.fma(t, si * r))
                else:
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
        self._combine[inverse](data)

    def transform_permuted[inverse: Bool](self, mut data: _ComplexBuffer):
        # A product is pointwise. Leave both forward spectra in the
        # same bit-reversed order and combine directly on the way back.
        comptime if Self.width == 1:
            self.transform[inverse](data)
        elif inverse:
            self._combine[True](data)
        else:
            var h = len(data.real) // 2
            while h:
                if h >= Self.width:
                    self._stage[Self.width, False, True](data, h)
                else:
                    self._stage[1, False, True](data, h)
                h //= 2

    def _combine[inverse: Bool](self, mut data: _ComplexBuffer):
        var h = 1
        while h < len(data.real):
            if h >= Self.width:
                self._stage[Self.width, inverse](data, h)
            else:
                self._stage[1, inverse](data, h)
            h *= 2


@inline(.always)
def _separate[
    w: Int
](
    mut result: _ComplexBuffer,
    z: _ComplexBuffer,
    roots: _ComplexBuffer,
    h: Int,
    k: Int,
):
    # SAFETY: [k,k+w) and its reflection lie strictly between
    # zero and h, on opposite sides of the midpoint. The roots
    # for the last stage occupy [h,2h).
    comptime V = SIMD[.float64, w]
    var a = z.real.unsafe_ptr().unsafe_load[width=w](k)
    var b = z.imag.unsafe_ptr().unsafe_load[width=w](k)
    var c = V(0)
    var d = V(0)
    comptime for j in range(w):
        c[j] = z.real[h - k - j]
        d[j] = z.imag[h - k - j]
    var cosine = roots.real.unsafe_ptr().unsafe_load[width=w](h + k)
    var sine = roots.imag.unsafe_ptr().unsafe_load[width=w](h + k)
    # Twice the transforms of even and odd samples, followed by
    # the final butterfly. F[h-k] is the conjugate of the difference.
    var er = a + c
    var ei = b - d
    var r = cosine.fma(b + d, sine * (c - a))
    var s = cosine.fma(c - a, -sine * (b + d))
    var a0 = (er + r) * 0.5
    var b0 = (ei + s) * 0.5
    var a1 = (er - r) * 0.5
    var b1 = (s - ei) * 0.5
    result.real.unsafe_ptr().unsafe_store[width=w](k, a0)
    result.imag.unsafe_ptr().unsafe_store[width=w](k, b0)
    comptime for j in range(w):
        result.real[h - k - j] = a1[j]
        result.imag[h - k - j] = b1[j]


def _paired_fft[w: Int](v: ImmSpan[Float64, _]) -> _ComplexBuffer:
    # For power-of-two n>=4 transform z_j = v_(2j) + i*v_(2j+1).
    # Hermitian symmetry recovers both transforms from each mirror pair.
    var half = len(v) // 2
    var z = _ComplexBuffer(half)
    for i in range(half):
        z.real[i] = v[2 * i]
        z.imag[i] = v[2 * i + 1]
    var roots = _Twiddles[w](len(v))
    roots.transform[False](z)
    var result = _ComplexBuffer(half + 1)
    result.real[0] = z.real[0] + z.imag[0]
    result.real[half] = z.real[0] - z.imag[0]
    result.real[half // 2] = z.real[half // 2]
    result.imag[half // 2] = -z.imag[half // 2]
    var k = 1
    comptime if w > 1:
        while k <= half // 2 - w:
            _separate[w](result, z, roots._roots, half, k)
            k += w
    while k < half // 2:
        _separate[1](result, z, roots._roots, half, k)
        k += 1
    return result^


def _chirp_root(phase: Int, n: Int) -> Tuple[Float64, Float64]:
    # exp(i*pi*phase/n) for a residue in [0,2n).
    var k = phase if phase <= n else phase - 2 * n
    var theta = Float64(pi) * (Float64(k) / Float64(n))
    var c = cos(theta)
    var s = sin(theta)
    if k == n:
        s = 0
    if abs(k) * 2 == n:
        c = 0
    return c, s


def _real_fft[w: Int](v: ImmSpan[Float64, _]) -> _ComplexBuffer:
    """Return frequencies 0 through floor(n/2), without normalization.

    Precondition 1 <= n <= 2^53, bounded scaled values. Only the
    indicated prefix is meaningful. Work O(n log(1+n)), space O(n).
    """
    comptime assert w in (1, 2, 4, 8), "invalid FFT width"
    var n = len(v)
    if n & (n - 1) == 0:
        if n >= 4:
            return _paired_fft[w](v)
        var data = _ComplexBuffer(n)
        for i in range(n):
            data.real[i] = v[i]
        _Twiddles[w](n).transform[False](data)
        return data^
    # Bluestein's identity 2jk = j² + k² - (j-k)² turns the transform
    # into a convolution. Pad to keep both signed lag ranges disjoint.
    var m = 1
    # Only frequencies k=0..floor(n/2) are needed. Their lags
    # k-j range from 1-n to floor(n/2). Store these distinct lags
    # modulo m, cutting the padding at many transform lengths.
    while m < n + n // 2:
        m *= 2
    var a = _ComplexBuffer(m)
    var b = _ComplexBuffer(m)
    var chirp = _ComplexBuffer(n // 2 + 1)
    var phase = 0
    for j in range(n):
        # j² modulo 2n by odd differences. This avoids overflow and
        # keeps trig arguments within [-pi,pi].
        var c, s = _chirp_root(phase, n)
        a.real[j] = v[j] * c
        a.imag[j] = -v[j] * s
        if j <= n // 2:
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
