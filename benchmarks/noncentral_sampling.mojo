"""Price stream-ordered noncentral draws separately from paired inputs."""
from std.benchmark import keep
from std.math import round
from std.os import abort
from datastructures import (
    NoncentralChiSquaredSampler,
    NoncentralFSampler,
    NoncentralBetaSampler,
    NoncentralTSampler,
)
from sampler_timing import measure_finite
from timing import header, measure


def _setup[kind: Int](name: StringSpan):
    def make(i: Int) -> Int:
        try:
            var delta = 2 + Float64(i % 16)
            comptime if kind == 0:
                keep(NoncentralChiSquaredSampler(5, delta))
            elif kind == 1:
                keep(NoncentralFSampler(5, 16, delta))
            elif kind == 2:
                keep(NoncentralBetaSampler(2.5, 8, delta))
            else:
                keep(NoncentralTSampler(5, delta))
            return i % 16
        except:
            abort("setup")

    measure(name, 1, "native", 32768, make)


def _scenarios(n: Int) raises:
    var z = List[Float64](capacity=n + 1)
    var y = List[Float64](capacity=n + 1)
    z.append(0)
    y.append(0)
    for i in range(n):
        z.append(Float64(37 * i % 257 - 128) / 32)
        y.append(Float64(19 * i % 129 + 1) / 8)
    var sampler = NoncentralTSampler(5, -1.25)
    var scalar = sampler.from_standards[1](z[1:], y[1:])
    comptime for w in [1, 2, 4, 8]:
        var batch = sampler.from_standards[w](z[1:], y[1:])
        if scalar != batch:
            raise Error("scenario mismatch")

        def run(i: Int) {imm z, y, n, sampler} -> Int:
            try:
                var data = sampler.from_standards[w](z[1:], y[1:])
                keep(data)
                return Int(round(1024 * (data[n // 2] + data[n - 1])))
            except:
                abort("scenarios")

        measure("scenarios", n, String("w", w), max(3, 65536 // n), run)


def main() raises:
    header()
    _setup[0]("chi-setup")
    _setup[1]("f-setup")
    _setup[2]("beta-setup")
    _setup[3]("t-setup")
    for n in [7, 257, 4099]:
        measure_finite("chi-small", NoncentralChiSquaredSampler(0.75, 2), n)
        measure_finite("chi", NoncentralChiSquaredSampler(5, 4), n)
        measure_finite("chi-large", NoncentralChiSquaredSampler(32, 100), n)
        measure_finite("f", NoncentralFSampler(5, 16, 4), n)
        measure_finite("beta", NoncentralBetaSampler(2.5, 8, 4), n)
        measure_finite("t", NoncentralTSampler(5, -1.25), n)
        _scenarios(n)
    _scenarios(65539)
