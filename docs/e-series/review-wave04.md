# E-series review after four waves

Implementation commits E001–E016 are present through
`d345b108a594211d944be3e361ddbec366b656df`, tree
`6ee1339789610be567d121e3997141dc73bca739`. The starting combined baseline
was `5080ef0a03fd3244fe429aa5c723ff0c00fc40b7`. All 16 components passed
native Apple arm64 build, tests, examples, package consumers and applicable
reference/benchmark checks. AMD component and full-wave verification remains
pending. Host access authentication is unavailable. The older D-series
verification records and pending historical Intel statuses are preserved.

| Mac verification | Native runners | Native cases | Failures / skips |
|---|---:|---:|---:|
| Combined baseline | 256 | 1308 | 0 / 0 |
| Wave 1 | 260 | 1314 | 0 / 0 |
| Wave 2 | 264 | 1325 | 0 / 0 |
| Wave 3 | 268 | 1336 | 0 / 0 |
| Wave 4 | 272 | 1347 | 0 / 0 |

Each wave also ran its source and separately packaged examples. All applicable
native driver checksums matched component panels. Wrapped consumers ran under
a process-level network denial profile. The independent network probe denied
a loopback connection with Operation not permitted. This documents the
consumer isolation and separately the offline full suite procedure.

## Reuse and API review

- Integer factor and Bézout operations share unsigned magnitude handling;
  checked power bounds use the pinned std.bit logarithm and masks provide a
  compile-time field policy for later random engines.
- VectorRead and MatrixRead carry independent coordinate type and dimensions.
  Fixed array, static strided and deletion views preserve backing origins and
  share existing layout validation. Swizzle's single-view overload satisfies
  the alias-sensitive transformation without weakening origin checks.
- CrossProductPolicy, DotProductPolicy and DeterminantPolicy each express a
  concrete arithmetic law. The shipped signed-wide and checked Float64
  implementations, together with independent user-defined sources/policies,
  exercise their extension points. The existing dynamic MatrixView and
  linear solvers remain useful for runtime-sized operations.
- Quaternion operations reuse the existing exact product accumulator and
  scaled normalization. The Hamilton lattice path, determinant specialization
  and bounded dot-sign shortcut for interpolation retain the general checked
  algorithms. The Mac measurements support the guarded specializations on
  tested workloads. General quaternion rotation with exact product sums has a
  measurable cost; its robustness contract is documented for future review.
- E010 replaces the original writable affine slice/transpose overlap with
  writable row/column deletion mapping, a distinct Boost operation. The
  queue still targets 144 net additions. Review the existing AliasSampler
  overlap at E029 and stdlib error functions at E075 before implementation.
- Proceed with local random-engine state and a bounded integer-word trait.
  Reuse seeding and range policy only where engine semantics coincide.

## Compile cost

On Apple M2 Pro, Mojo 1.3.0 (421b1046), repeatedly run the default offline
locked `build` task on the exact tracked tree using its platform scratch lock.
Three repeated package precompiles under ordinary system load include Pixi
startup and produce these wall-time samples and package sizes.

| Tree | Seconds (three samples) | Median seconds | Package bytes |
|---|---|---:|---:|
| Combined baseline | 5.18, 5.25, 5.17 | 5.18 | 3519011 |
| Wave 4 | 5.35, 5.34, 5.29 | 5.34 | 3614314 |

Package size increased by 95303 bytes (2.7%) and median build wall time by
0.16 s (3.1%). This is a preliminary local measurement, not an architecture-
wide compile-time claim. There are 16 additional durable test runners and
39 additional test cases. The Linux Pixi lock SHA-256 remains
`0ae459070d51a45477a99c4139bfee34b8b9108f7417c0814664321f84b04aa0`; the
Mac verification lock is separate and has SHA-256
`216004c9f450c0be9654cf7ec5cc325d98be1c583044afd37f9d2fa3b0e55ce9`.
Raw machine details and timings remain outside Git. Reassess after wave 8.
