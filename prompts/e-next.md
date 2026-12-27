# Kiln E145–E192 · Blue1 roadmap

The [first 144 assignments](e-series.md) reached the package.
This continuation follows a December 27, 2026 inspection of local
Boost headers, Kiln exports through E144 and F116, and the pinned
Mojo standard library. The [package index](../docs/roadmap.md)
records what has shipped. A row is a plan until it has a review.

## Priorities

1. Give integer and fraction calculations a way past fixed storage
   limits. The existing `decimal` module has a bounded private natural
   number for binary64 conversion. Keep its capacity proof local.
   Share the public operations developed here across the next waves.
2. Use native 128-bit words for fixed-size work. Add rounding policies
   and static ratios where the existing runtime rational and checked
   integer APIs leave a gap. Preserve current tick behavior.
3. Build decimal arithmetic from exact coefficients. Specify precision,
   rounding and exponent limits separately from binary text conversion.
4. Extend dense and sparse linear algebra with symmetry, complex data
   and tensor contractions. Reuse typed views and existing storage.
5. Extend Dopri5 and Verlet coverage with alternate stages, integration
   drivers and stiff problems. Keep callback lifetimes explicit.

Preserve the [E acceptance checks](e-series.md#acceptance) and the
[shared workflow](shared.md). Use short focused tasks, independent
native oracles and separate Boost drivers. Declare numerical budgets
before comparing. Verify any shared definitions against both queues.
Reassess after each group of four and inspect local Boost again after
E192. The links use the revisions in the inspected
[Boost tree](https://github.com/boostorg/boost/tree/6934358351116f9308d3893b63a2f1512dd74613)
under the [Boost Software License](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt).

## Wave 37 · Owned integers

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E145 | Signed arbitrary-precision addition, subtraction and order. | Carries, borrows, signed minima, equal magnitudes, zero and independent copies. | [cpp_int/add](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_int/add.hpp) |
| E146 | Multiply signed multiword values. | Check long products, asymmetric operands, all-one limbs and distributivity. | [cpp_int/multiply](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_int/multiply.hpp) |
| E147 | Parse and print integers in bases 2 through 36. | Strict syntax, signs, complete consumption, canonical spelling and repeated division. | [cpp_int](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_int.hpp) |
| E148 | Import and export magnitude bytes in either order. | Offset subspans, zero, sign, padding and partial words. | [cpp_int/import_export](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_int/import_export.hpp) |

## Wave 38 · Quotients and bits

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E149 | Return truncating quotient and remainder together. | Check qd+r, remainder bounds, normalization shifts and quotient corrections. | [cpp_int/divide](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_int/divide.hpp) |
| E150 | Shift signed values by arbitrary nonnegative counts. | Verify arithmetic right shift, large zero fills and cross-word boundaries. | [cpp_int/bitwise](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_int/bitwise.hpp) |
| E151 | Support bitwise set operations with sign extension. | Compare low bits and signed identities across unequal lengths. | [cpp_int/bitwise](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/cpp_int/bitwise.hpp) |
| E152 | Return an integer square root with its exact residual. | Test neighboring squares, prefix lengths and negative input rejection. | [integer](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/integer.hpp) |

## Wave 39 · Exact fractions

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E153 | Normalize signed ratios with arbitrary-sized components. | Check unique zero, positive denominator, reduced form and zero denominator failures. | [rational_adaptor](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/rational_adaptor.hpp) |
| E154 | Add and subtract exact ratios with shared factors. | Compare cross products, common denominators and near cancellation. | [rational_adaptor](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/rational_adaptor.hpp) |
| E155 | Cross-cancel factors for multiplication, division and inversion. | Check inverse identities, zero division and repeated products. | [rational_adaptor](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/rational_adaptor.hpp) |
| E156 | Convert exact ratios to binary64 with nearest-even rounding. | Probe adjacent significands, subnormal ties and overflow using exact midpoint comparisons. | [detail/generic_interconvert](https://github.com/boostorg/multiprecision/blob/a585504efa59a27ab9c1a2d4f1daca6b152f6588/include/boost/multiprecision/detail/generic_interconvert.hpp) |

## Wave 40 · Wide machine integers

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E157 | Saturate addition, subtraction and multiplication over signed and unsigned 128-bit operands. | Use exact integers to classify overflow, cancellation and signed minima. | [numeric](https://github.com/boostorg/int128/blob/7f968d325ad8e8143a15d46f79bed5d3ae0988bc/include/boost/int128/numeric.hpp) |
| E158 | Compute quotient and signed residual under directed and nearest rounding. | Enumerate ties with both divisor signs, division by zero and the signed overflow case. | [numeric](https://github.com/boostorg/int128/blob/7f968d325ad8e8143a15d46f79bed5d3ae0988bc/include/boost/int128/numeric.hpp) |
| E159 | Compute an overflow-safe integer midpoint rounded toward the first operand. | Compare ordered endpoints, reversals, mixed signs and odd differences. | [numeric](https://github.com/boostorg/int128/blob/7f968d325ad8e8143a15d46f79bed5d3ae0988bc/include/boost/int128/numeric.hpp) |
| E160 | Transfer 128-bit words as signed and unsigned fixed-width byte fields. | Check both byte orders and unaligned buffers against component bytes. | [byte_conversions](https://github.com/boostorg/int128/blob/7f968d325ad8e8143a15d46f79bed5d3ae0988bc/include/boost/int128/byte_conversions.hpp) |

## Wave 41 · Static ratios

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E161 | Represent a reduced signed ratio as a compile-time value. | Check zero, negative denominators, out-of-range results and bad declarations. | [ratio_fwd](https://github.com/boostorg/ratio/blob/6eceadad2eb04f00b8cae5e400f7bee34c2d501f/include/boost/ratio/ratio_fwd.hpp) |
| E162 | Compose compile-time ratios under exact arithmetic. | Verify cross-cancellation and compile failures for unrepresentable answers. | [ratio_fwd](https://github.com/boostorg/ratio/blob/6eceadad2eb04f00b8cae5e400f7bee34c2d501f/include/boost/ratio/ratio_fwd.hpp) |
| E163 | Compare compile-time fractions without narrowing products. | Probe nearly equal neighbors and extremes compared with exact fractions. | [ratio_fwd](https://github.com/boostorg/ratio/blob/6eceadad2eb04f00b8cae5e400f7bee34c2d501f/include/boost/ratio/ratio_fwd.hpp) |
| E164 | Choose a common tick by computing a rational greatest common divisor. | Check mixed unit grids for integral multiples and minimal conversion. | [ratio](https://github.com/boostorg/ratio/blob/6eceadad2eb04f00b8cae5e400f7bee34c2d501f/include/boost/ratio/ratio.hpp) |

## Wave 42 · Decimal quantities

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E165 | Store finite base-ten coefficients and exponents at decimal64 precision. | Check the exponent range, carry on rounding, zero and tie rules. | [decimal64_t](https://github.com/boostorg/decimal/blob/4f95b7e0dd3e5865e45b86ceec584f6391ec40e0/include/boost/decimal/decimal64_t.hpp) |
| E166 | Compare and combine decimal quantities with different scales. | Check cancellation and large exponent gaps using an exact rational oracle. | [detail/add_impl](https://github.com/boostorg/decimal/blob/4f95b7e0dd3e5865e45b86ceec584f6391ec40e0/include/boost/decimal/detail/add_impl.hpp) |
| E167 | Parse and format decimal values directly in base ten. | Check subnormals, complete consumption, canonical exponent spelling and ties. | [charconv](https://github.com/boostorg/decimal/blob/4f95b7e0dd3e5865e45b86ceec584f6391ec40e0/include/boost/decimal/charconv.hpp) |
| E168 | Round a decimal to a specified quantum. | Test finer and coarser quanta, precision exhaustion and idempotence. | [detail/quantize_impl](https://github.com/boostorg/decimal/blob/4f95b7e0dd3e5865e45b86ceec584f6391ec40e0/include/boost/decimal/detail/quantize_impl.hpp) |

## Wave 43 · Decimal arithmetic

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E169 | Multiply decimal coefficients and round once. | Compare exact integer products, exponents, subnormal boundaries and range errors. | [decimal64_t](https://github.com/boostorg/decimal/blob/4f95b7e0dd3e5865e45b86ceec584f6391ec40e0/include/boost/decimal/decimal64_t.hpp) |
| E170 | Divide decimals with guarded quotient rounding. | Probe repeating results, zero division and rounding boundaries. | [detail/div_impl](https://github.com/boostorg/decimal/blob/4f95b7e0dd3e5865e45b86ceec584f6391ec40e0/include/boost/decimal/detail/div_impl.hpp) |
| E171 | Compute a fused decimal multiply-add. | Use exact product-plus-offset cases where separate rounding differs. | [detail/cmath/fma](https://github.com/boostorg/decimal/blob/4f95b7e0dd3e5865e45b86ceec584f6391ec40e0/include/boost/decimal/detail/cmath/fma.hpp) |
| E172 | Step through neighboring decimal values. | Check zero, powers of ten, unequal adjacent spacings and finite limits. | [detail/cmath/next](https://github.com/boostorg/decimal/blob/4f95b7e0dd3e5865e45b86ceec584f6391ec40e0/include/boost/decimal/detail/cmath/next.hpp) |

## Wave 44 · Structured matrices

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E173 | Store symmetric matrices by one chosen triangle. | Compare dense expansion, reflection and mutating either half. | [symmetric](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/symmetric.hpp) |
| E174 | Multiply a packed symmetric matrix by a vector. | Check independent dense products on odd sizes and off-diagonal contributions. | [symmetric](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/symmetric.hpp) |
| E175 | Store and access complex Hermitian matrices. | Verify conjugate reflection, real diagonals and invalid updates. | [hermitian](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/hermitian.hpp) |
| E176 | Apply symmetric rank-one updates. | Check an independent outer product and unchanged values on failure. | [blas](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/blas.hpp) |

## Wave 45 · Tensor contractions

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E177 | Compute a tensor outer product. | Confirm rank addition, row-major order and zero axes. | [tensor/multiplication](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/tensor/multiplication.hpp) |
| E178 | Contract one axis with a vector. | Compare explicit multi-indices on permuted and strided inputs. | [tensor/multiplication](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/tensor/multiplication.hpp) |
| E179 | Contract a chosen mode with a matrix. | Check rectangular maps, identity and changed extents. | [tensor/multiplication](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/tensor/multiplication.hpp) |
| E180 | Contract two tensors over matched axes. | Check order, duplicate axes, full contraction and shape mismatch. | [tensor/multiplication](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/tensor/multiplication.hpp) |

## Wave 46 · Explicit ODE methods

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E181 | Advance by classical fourth-order Runge–Kutta. | Check stage times, step halving and unchanged state on invalid derivatives. | [stepper/runge_kutta4_classic](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/runge_kutta4_classic.hpp) |
| E182 | Compute a modified midpoint estimate with a selectable substep count. | Compare hand stages on a harmonic oscillator and reject invalid counts. | [stepper/modified_midpoint](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/modified_midpoint.hpp) |
| E183 | Return the Cash–Karp embedded step and error. | Check both formulas and polynomial systems in both directions. | [stepper/runge_kutta_cash_karp54](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/runge_kutta_cash_karp54.hpp) |
| E184 | Integrate an exact number of steps with an observer. | Test the zero-step path, reverse time, observer failures and clock drift. | [integrate/integrate_n_steps](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/integrate/integrate_n_steps.hpp) |

## Wave 47 · Adaptive integration

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E185 | Integrate to a finite endpoint with a controlled stepper. | Check clipping to the last step, accepted/rejected counts and representable progress. | [integrate/integrate_adaptive](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/integrate/integrate_adaptive.hpp) |
| E186 | Observe solutions on a specified time grid. | Compare analytic solutions, repeated and reverse times, and dense interpolation. | [integrate/integrate_times](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/integrate/integrate_times.hpp) |
| E187 | Bound attempts between accepted observations. | Provoke stagnation, step rejection and exhaustion with deterministic callbacks. | [integrate/max_step_checker](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/integrate/max_step_checker.hpp) |
| E188 | Compose ordered observers with early error propagation. | Check observation order, side effects, nested state and failure position. | [integrate/observer_collection](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/integrate/observer_collection.hpp) |

## Wave 48 · Stiff and separable systems

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E189 | Advance a separable system with symplectic Euler. | Check the two update phases and long-run oscillator energy bounds. | [stepper/symplectic_euler](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/symplectic_euler.hpp) |
| E190 | Compose higher-order symplectic stages. | Check reversible trajectories and convergence with independent Hamiltonian fixtures. | [stepper/symplectic_rkn_sb3a_mclachlan](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/symplectic_rkn_sb3a_mclachlan.hpp) |
| E191 | Solve a backward Euler step with a supplied Jacobian. | Check stiff scalar decay, singular systems and bounded nonlinear iteration. | [stepper/implicit_euler](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/implicit_euler.hpp) |
| E192 | Solve a linearly implicit Rosenbrock step with an error estimate. | Compare analytic stiff systems, time derivatives, stage failures and tolerance scaling. | [stepper/rosenbrock4](https://github.com/boostorg/odeint/blob/485a46baa908df8569756ae80d72b0861427788c/include/boost/numeric/odeint/stepper/rosenbrock4.hpp) |
