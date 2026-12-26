"""Offset columns of moduli, characteristics, angles and Jacobi arguments."""

from std.collections import ImmSpan
from std.math import ldexp, pi
from datastructures import (
    JacobiElliptic,
    SpecialFunctionError,
    ellint_1_many,
    ellint_2_many,
    ellint_3_many,
    jacobi_elliptic_many,
)


struct EllipticInputs(Movable):
    var k: List[Float64]
    var v: List[Float64]
    var phi: List[Float64]
    var u: List[Float64]

    def __init__(out self, n: Int, g: Int):
        self.k = List[Float64](length=n + 1, fill=0)
        self.v = List[Float64](length=n + 1, fill=0)
        self.phi = List[Float64](length=n + 1, fill=0)
        self.u = List[Float64](length=n + 1, fill=0)
        for i in range(n):
            var k = Float64(1 + (i * 313 + g * 97 + 53) % 1023) / 1024
            var v = Float64((i * 179 + g * 23 + 19) % 1536 - 512) / 1024
            var phi = Float64((i * 73 + g * 19 + 53) % 1027 - 513) / 384
            var u = Float64((i * 237 + g * 71 + 71) % 1027 - 513) / 128
            match g:
                case 1 | 7:
                    k = 1 - ldexp(Float64(1), Int32(-1 - i % 53))
                    v = 1 - ldexp(Float64(1), Int32(-1 - i * 7 % 53))
                    if g == 7:
                        phi = pi / 2 + ldexp(
                            Float64(-1 if i % 2 else 1), Int32(-1 - i % 52)
                        )
                case 2:
                    v = -ldexp(1 + k, Int32(i * 41 % 94))
                case 3:
                    phi *= 23
                    u *= 13
                case 4:
                    phi = ldexp(phi, Int32(i % 46))
                    u = ldexp(u, Int32(i * 23 % 44))
                case 5:
                    k = ldexp(k, Int32(-(i % 520)))
                    phi = ldexp(phi, Int32(-(i % 1000)))
                    u = ldexp(u, Int32(-(i % 1000)))
                case 6:
                    v = -1 - 31 * k
                    u *= 2
                case _:
                    pass
            self.k[i + 1] = k
            self.v[i + 1] = v
            self.phi[i + 1] = phi
            self.u[i + 1] = u

    def integral[
        w: Int
    ](self, op: Int) raises SpecialFunctionError -> List[Float64]:
        var k = ImmSpan(self.k)[1:]
        var v = ImmSpan(self.v)[1:]
        var a = ImmSpan(self.phi)[1:]
        match op:
            case 0:
                return ellint_1_many[w](k)
            case 1:
                return ellint_1_many[w](k, a)
            case 2:
                return ellint_2_many[w](k)
            case 3:
                return ellint_2_many[w](k, a)
            case 4:
                return ellint_3_many[w](k, v)
            case _:
                return ellint_3_many[w](k, v, a)

    def jacobi[
        w: Int
    ](self) raises SpecialFunctionError -> List[JacobiElliptic]:
        return jacobi_elliptic_many[w](ImmSpan(self.k)[1:], ImmSpan(self.u)[1:])
