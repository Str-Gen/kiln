"""Deterministic, shifted arguments for the real symmetric integrals."""

from std.collections import ImmSpan
from std.math import ldexp

from datastructures import (
    SpecialFunctionError,
    ellint_rc_many,
    ellint_rf_many,
    ellint_rd_many,
    ellint_rj_many,
)


struct CarlsonInputs(Movable):
    var x: List[Float64]
    var y: List[Float64]
    var z: List[Float64]
    var p: List[Float64]
    var r: List[Float64]

    def __init__(out self, n: Int, group: Int):
        self.x = List[Float64](length=n + 1, fill=0)
        self.y = List[Float64](length=n + 1, fill=0)
        self.z = List[Float64](length=n + 1, fill=0)
        self.p = List[Float64](length=n + 1, fill=0)
        self.r = List[Float64](length=n + 1, fill=0)
        for i in range(n):
            var x = Float64(1 + (313 * i + 97 * group + 53) % 1027) / 128
            var y = Float64(1 + (179 * i + 47 * group + 97) % 1027) / 128
            var z = Float64(1 + (73 * i + 3 * group + 17) % 1027) / 128
            var p = Float64(1 + (237 * i + 15 * group + 9) % 1027) / 128
            match group:
                case 1:
                    x = 0
                case 2:
                    y = x * (1 + ldexp(y, -48))
                    z = x * (1 - ldexp(z, -48))
                    p = x * (1 + ldexp(p, -48))
                case 3:
                    z = y
                    p = y
                case 4:
                    var scale = ldexp(Float64(1), Int32((i * 131) % 1281 - 640))
                    x *= scale
                    y *= scale
                    z *= scale
                    p *= scale
                case 5:
                    x = ldexp(x, Int32((i * 131) % 633 - 316))
                    y = ldexp(y, Int32((i * 71) % 633 - 316))
                    z = ldexp(z, Int32((i * 13) % 633 - 316))
                    p = ldexp(p, Int32((i * 33) % 633 - 316))
                case 6:
                    p = -p
                case 7:
                    p = ldexp(p, Int32(-(i % 1000)))
                case 8:
                    x = 0
                    p = -p
                case 9:
                    p = ldexp(p, Int32(i % 1000))
                case 10:
                    x = ldexp(x, Int32(-(i * 31 % 1000)))
                    y = ldexp(y, Int32(i * 13 % 1000))
                    z = ldexp(z, Int32(i * 7 % 900))
                    p = -ldexp(p, Int32(-(i * 41 % 710)))
                case _:
                    pass
            self.x[i + 1] = x
            self.y[i + 1] = y
            self.z[i + 1] = z
            self.p[i + 1] = p
            self.r[i + 1] = -y if p < 0 else y

    def values[
        w: Int
    ](self, op: Int) raises SpecialFunctionError -> List[Float64]:
        var x = ImmSpan(self.x)[1:]
        var y = ImmSpan(self.y)[1:]
        var z = ImmSpan(self.z)[1:]
        match op:
            case 0:
                return ellint_rc_many[w](x, ImmSpan(self.r)[1:])
            case 1:
                return ellint_rf_many[w](x, y, z)
            case 2:
                return ellint_rd_many[w](x, y, z)
            case _:
                return ellint_rj_many[w](x, y, z, ImmSpan(self.p)[1:])
