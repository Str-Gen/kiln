# Direct linear systems

[Source](../src/datastructures/linear_systems.mojo) ·
[example](../examples/linear_systems.mojo) ·
[tests](../tests/test_linear_systems.mojo) ·
[driver](../benchmarks/linear_systems.mojo)

Run `pixi run test-linear-systems` and `pixi run example-linear-systems`.
Follow the [verification protocol](horizon.md#verification-method).
Tables give median nanoseconds per call (MAD) on AMD CPU 3,
seven batches after two warmups. Prepare fixtures and validate
results outside timing. Byte counts exclude allocator overhead.
Intel verification is pending under the shared lock.

Inputs use [MatrixView](dense-matrix.md) and immutable spans.
Factors own row-major Float64 data. Copies are independent.
Repeated queries return fresh results and leave all arguments
unchanged even on failure. Use finite data and gradual underflow.
The pinned stdlib supplies scalar arithmetic and spans. No matching
factorization interface was identified. See also CLRS fourth
edition chapter 28 for matrix algorithms and substitution.

## C105 · Cholesky factorization

`CholeskyFactorization` checks square shape, storage size, all
entries for finiteness and exact symmetry. Order zero is valid.
For j≤i subtract products of preceding lower entries from Aᵢⱼ
with fused updates. The remaining term in LLᵀ is LᵢⱼLⱼⱼ.
Divide by the positive earlier diagonal, or take the positive
square root on the diagonal. Thus each processed entry satisfies
the reconstruction identity up to rounding. Report the first
nonpositive computed pivot with its zero-based index. Reject
nonfinite arithmetic and lost nonzero quotients. A nearly
singular positive definite input can fail in finite precision.

Construction costs O(n³+1) with 8n² retained bytes, including
upper zeros. `lower()` copies that storage. `solve` requires
n finite values and applies C47 twice using a transpose view.
O(n²+1) time with n temporary and n output values. Check empty,
negative-stride, indefinite, singular and asymmetric inputs.
Recover dyadic factors exactly through n=33. Compare solutions
to pivoted LU within 10⁻¹² on well-conditioned fixtures.
[Boost.uBLAS](references.md#c105--positive-definite-systems)
matched 10,400 solution entries on AMD.

Factor reuse had lower medians at all five sizes.

| n | AMD reuse | AMD rebuild |
|---|---:|---:|
| 1 | 40.6 (0.024) | 64.8 (1.3) |
| 16 | 338 (1.8) | 1.05e+03 (4.5) |
| 64 | 3.68e+03 (3.8) | 2.76e+04 (2.8e+02) |
