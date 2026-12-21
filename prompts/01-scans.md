# Harden ordered prefix scans

Use the Kiln working agreement below or read prompts/shared.md in the repo.
Default host is blue0. Start from the existing scan.mojo, monoid.mojo,
tests/test_scan.mojo and docs/scan.md. Preserve inclusive_scan and
exclusive_scan, their seeded left-fold semantics and all old imports.

Deliver a measured portable SIMD fast path for an appropriate integer sum
domain, retaining the generic scalar implementation. First prove that the
lane grouping preserves the result under the chosen overflow contract.
A representable sequence of scalar prefixes can contain an overflowing
intermediate subrange sum. Cover that case explicitly. Restrict specialization
to a proven domain or use defined modular arithmetic with verified conversion.
Keep arbitrary monoids, strings and order-sensitive operations on the exact
ordered path unless their laws justify reordering.

- Preserve Θ(n+1) work, one owned output and constant scratch for fixed target
  width. Account for shuffle stages as a function of width. Carry the last
  prefix across blocks. Test both modes with nonidentity seeds, offsets,
  widths 1, 2, 4 and target width, and lengths around each block boundary.
- Keep the existing stdlib sort oracle for prefix minima and maxima. Check
  whether the pinned library has acquired a direct scan. Otherwise retain
  exhaustive independent prefix sums and compare every optimized output
  with the scalar path. Test empty input, repeated extrema and owned values.
- Replay the recorded Boost.Algorithm inclusive_scan and exclusive_scan
  traces at the selected revisions. Extend to long inputs and integer boundary
  cases with a reference type that avoids undefined signed overflow.
- Benchmark tiny batches and bandwidth-sized arrays. Inspect generated code
  for the selected specialization. Keep the scalar default if the measured
  fast path loses. Report even a negative result. Do not add threads here.
