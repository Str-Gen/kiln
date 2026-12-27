# E189–E192 · Separable and stiff ODE steps

[API](../stiff-steps.md) · [Comparison](../references.md#boostodeint-separable-and-stiff-steps) · [Driver](../../benchmarks/stiff_stepper.mojo)

## Two kinds of structure

A drift changes only q and a kick changes only p. Apply the other
derivative to the updated vector. Symplectic Euler preserves
q² + p² + hqp on the unit oscillator in exact arithmetic. The
test follows that invariant for 16,384 steps. The symmetric SB3A
composition alternates six drifts with five kicks, reversing
their order when stepping back. The tests retrace a nonlinear
pendulum and measure fourth-order convergence on the oscillator.

Both implicit schemes factor a shifted Jacobian once with partial
pivoting. Backward Euler solves the residual equation with the
same approximate derivative at each iterate. A hard correction
limit catches a poor approximation. Rosenbrock multiplies its
stage equations by h/4 before solving. I − hJ/4 stays representable
on the small-step fixture at h = 10⁻³⁰⁹, where 4/h would overflow.

## Time as a state variable

Augment the system with t′ = 1. In a Rosenbrock row the correction
for that coordinate is h dᵢ. Substitution into the constant clock
equation gives

    dᵢ = (1 + Σⱼ<ᵢ cᵢⱼ dⱼ)/4.

The first four coefficients computed from the pinned c rows
are 0.25, −0.1043, 0.1035 and about −0.0362. The reference
default uses a positive d₄. This term multiplies the partial
time derivative and vanishes on autonomous systems.

For y′ = −2y + t starting at one, the value at t = 1 is
1.25 exp(−2) + 0.25. Absolute endpoint errors follow. The third
column uses the unmodified direct Boost default. The last column
changes only the sign of d₄ in the supplied coefficient policy.

| Steps | Kiln | Boost default | Boost with negative d₄ |
|---:|---:|---:|---:|
| 8 | 9.884 × 10⁻⁷ | 1.914 × 10⁻³ | 9.884 × 10⁻⁷ |
| 16 | 6.089 × 10⁻⁸ | 9.395 × 10⁻⁴ | 6.089 × 10⁻⁸ |
| 32 | 3.778 × 10⁻⁹ | 4.654 × 10⁻⁴ | 3.778 × 10⁻⁹ |
| 64 | 2.352 × 10⁻¹⁰ | 2.316 × 10⁻⁴ | 2.352 × 10⁻¹⁰ |

The independent native test also integrates a coupled, forced
rotation and its autonomous extension. It checks both against
a solution constructed from sine, cosine and time.

## Direct checks

Require normalized state differences at most 5 × 10⁻¹¹ using
max(1, |reference|) as the divisor. Require absolute correction
differences at most 10⁻¹¹. All 16,384 clocks matched. Counts
include both position and momentum in separable problems and
both state and error in Rosenbrock problems.

| Reference | Values | Largest difference |
|---|---:|---:|
| Symplectic Euler | 81,976 | 4.45 × 10⁻¹⁶ |
| SB3A | 81,976 | 7.78 × 10⁻¹⁶ |
| Backward Euler | 40,988 | 5.04 × 10⁻¹⁶ |
| Rosenbrock with negative d₄ | 81,976 | 2.05 × 10⁻¹⁵ |
| Default Rosenbrock with t′ = 1 | 81,976 | 2.05 × 10⁻¹⁵ |
| Default Rosenbrock directly on autonomous cases | 41,024 | 2.05 × 10⁻¹⁵ |

Direct default Rosenbrock exceeded the bounds on all 40,952
values from forced cases, with largest difference 0.000445.
These disagreements are separate from the 409,916 passing
comparisons. The adjusted and unmodified augmented solvers
agree with the negative sign used in Kiln.

Native tests include malformed rates in each phase, nonfinite
lanes, invalid Jacobians, singular systems, pivot swaps, reverse
steps, a nonlinear residual, budget exhaustion and scalar/SIMD
identity. Five rejected builds cover unsupported widths, invalid
borrows and an incomplete Jacobian signature.

## Measurements

Use the [wave 42 settings](review-wave42.md#measurements).
Initialize element i to (1 + i mod 19)/16. Include construction,
eight steps of length 1/16 and disposal. Use a unit oscillator
with equal starting coordinates and momenta at dimensions 1, 3,
17, 65, 257 and 1,027. Use y′ᵢ = −8yᵢ + yᵢ₊₁/2 with zero past
the end for stiff steps up to dimension 65. Consume the last
component and include the first Rosenbrock correction in its
checksum. All 4,620 checksums matched at the driver's resolution.

Three processes each ran two warmup and seven measured batches.
Use max(2,⌊b/n⌋) repetitions with b = 2,048 and 512 for the
separable methods. Use max(2,⌊b/n²⌋) with b = 256 and 128 for the
stiff methods. Median ± median absolute deviation in ns follows.

| Method | n | Initial scalar | Final scalar | Final width 16 | Boost |
|---|---:|---:|---:|---:|---:|
| Symplectic Euler | 1,027 | 20,416 ± 90 | 19,630 ± 5 | 10,696 ± 10 | 2,429 ± 46 |
| McLachlan | 1,027 | 98,990 ± 496 | 88,474 ± 110 | 45,163 ± 20 | 12,800 ± 91 |
| Backward Euler | 65 | 412,779 ± 1,337 | 97,117 ± 161 | 90,452 ± 115 | 219,787 ± 445 |
| Rosenbrock | 65 | 495,078 ± 1,443 | 179,606 ± 185 | 170,958 ± 276 | 408,131 ± 846 |

Fusing rate and result checks with the vector update helped
separable motion. At n = 1,027 McLachlan took 64,543, 56,676
and 52,494 ns at widths 2, 4 and 8. Boost remained faster there.
Skipping trailing LU updates with a zero multiplier benefits
the triangular Jacobian in this benchmark. Dense factors can
still take cubic time. At n = 1 scalar backward Euler took 730 ns
and Rosenbrock took 1,818 ns versus Boost's 364 and 805 ns.

## Integration

The eight focused tasks took 5.7 seconds. Eight clients against
the precompiled package took 5.5 seconds. The four existing
solver and matrix runners passed separately after the LU change.
The lock stayed unchanged, formatting preserved 1,523 files and
the package measured 5,737,161 bytes. All 910 tasks passed on
seven workers in 354.8 seconds. The 456 runners covered 2,155
reported cases and three standalone checks beside 454 examples.
Generic x86-64 ran all 18 focused cases. Both sets of clients
and the driver compiled for generic Linux AArch64. Intel and
Arm execution are pending.
Documentation checks followed 695 relative links.
