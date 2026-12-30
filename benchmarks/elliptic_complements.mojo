"""Time scalar calls, independent RF/RD and unaligned elliptic batches."""

from std.benchmark import keep
from std.collections import ImmSpan
from std.math import abs, round, sqrt
from datastructures import (
    ellint_rd,
    ellint_rf,
    ellint_rg,
    ellint_rg_many,
    ellint_d,
    ellint_d_many,
    heuman_lambda,
    heuman_lambda_many,
    jacobi_zeta,
    jacobi_zeta_many,
)
from timing import header, measure


enum _Op(Equatable, ImplicitlyCopyable):
    case rg
    case complete
    case partial
    case zeta
    case heuman


def _scalar[
    op: _Op, separate: Bool
](x: Float64, k: Float64, p: Float64, z: Float64) raises -> Float64:
    comptime match op:
        case .rg:
            comptime if separate:
                # The input panel has 0<=x<1, 0<k<1 and z>=1.
                var a = min(x, k) / z
                var b = max(x, k) / z
                var f = ellint_rf(a, 1, b)
                var d = ellint_rd(a, 1, b)
                return sqrt(z) * (
                    (b * f + (b - a) * (1 - b) * d / 3 + sqrt(a / b)) * 0.5
                )
            else:
                return ellint_rg(x, k, z)
        case .complete:
            return ellint_d(k)
        case .partial:
            return ellint_d(k, p)
        case .zeta:
            return jacobi_zeta(k, p)
        case .heuman:
            return heuman_lambda(k, p)


def _values[
    op: _Op, w: Int
](
    x: ImmSpan[Float64, _],
    k: ImmSpan[Float64, _],
    p: ImmSpan[Float64, _],
    z: ImmSpan[Float64, _],
) raises -> List[Float64]:
    comptime if w == 0 or w == -1:
        var out = List[Float64](length=len(x), fill=0)
        for i in range(len(x)):
            out[i] = _scalar[op, w == -1](x[i], k[i], p[i], z[i])
        return out^
    else:
        comptime match op:
            case .rg:
                return ellint_rg_many[w](x, k, z)
            case .complete:
                return ellint_d_many[w](k)
            case .partial:
                return ellint_d_many[w](k, p)
            case .zeta:
                return jacobi_zeta_many[w](k, p)
            case .heuman:
                return heuman_lambda_many[w](k, p)


def _check[
    op: _Op, w: Int
](
    name: StringSpan,
    model: List[Float64],
    x: ImmSpan[Float64, _],
    k: ImmSpan[Float64, _],
    p: ImmSpan[Float64, _],
    z: ImmSpan[Float64, _],
) raises:
    var n = len(x)
    var trial = _values[op, w](x, k, p, z)
    for i in range(n):
        if not (
            abs(trial[i] - model[i]) <= 2e-13 * max(Float64(1), abs(model[i]))
        ):
            raise Error("elliptic batch mismatch")

    def run(rep: Int) {x, k, p, z} -> Int:
        try:
            var result = _values[op, w](x, k, p, z)
            keep(result)
            var checksum = 0
            for value in result:
                checksum += Int(round(value * 1e6))
            return checksum
        except:
            return -1

    var label = (
        String("separate") if w
        == -1 else String("scalar") if w
        == 0 else "w" + String(w)
    )
    measure(name, n, label, max(2, 8192 // n), run)


def _case[
    op: _Op
](
    name: StringSpan,
    x: ImmSpan[Float64, _],
    k: ImmSpan[Float64, _],
    p: ImmSpan[Float64, _],
    z: ImmSpan[Float64, _],
) raises:
    var model = _values[op, 0](x, k, p, z)
    comptime if op == _Op.rg:
        _check[op, -1](name, model, x, k, p, z)
    comptime for width in [0, 1, 2, 4, 8]:
        _check[op, width](name, model, x, k, p, z)


def main() raises:
    header()
    for n in [7, 33, 257, 4099]:
        var x = List[Float64](length=n + 1, fill=0)
        var k = x.copy()
        var p = x.copy()
        var z = x.copy()
        for i in range(n):
            x[i + 1] = Float64((17 * i + 2) % 127) / 128 if i % 7 else 0
            k[i + 1] = Float64(1 + (37 * i + 3) % 257) / 260
            p[i + 1] = Float64((19 * i + 5) % 513 - 256) / 64
            z[i + 1] = 1 + abs(p[i + 1])
        _case[_Op.rg]("rg", x[1:], k[1:], p[1:], z[1:])
        _case[_Op.complete]("complete", x[1:], k[1:], p[1:], z[1:])
        _case[_Op.partial]("partial", x[1:], k[1:], p[1:], z[1:])
        _case[_Op.zeta]("zeta", x[1:], k[1:], p[1:], z[1:])
        _case[_Op.heuman]("heuman", x[1:], k[1:], p[1:], z[1:])
