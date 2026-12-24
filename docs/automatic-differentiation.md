# Automatic differentiation

Use a [Taylor jet](../examples/taylor_jet.mojo) for several derivatives
along one direction, or a [gradient tape](../examples/gradient_tape.mojo)
for derivatives of a few outputs with respect to many inputs. Both
operate on Float64 values in 1, 2, 4 or 8 lanes. Each lane is a separate
problem. Width one uses scalar Float64. The caller chooses all arguments
and the library keeps no global recording state.

The shared `DifferentiationError` reports nonfinite inputs, a domain
error, a nonfinite computed result, an out-of-range derivative or node
index, or an invalid vector shape. A single bad lane rejects the whole
operation. Arithmetic follows Float64, including underflow. Cancellation,
intermediate overflow and a poorly conditioned expression can still limit
accuracy. The native tests compare the overlapping elementary functions
in Mojo 1.3.0 and independent derivatives. The derivative propagation is
in the library. See the [Boost.Math checks](references.md#derivative-panels).

## Forward Taylor coefficients

`TaylorJet[p, width=1]` owns p + 1 vectors for compile-time order
0 ≤ p ≤ 16. Its coefficient k is the derivative with respect to t at
t = 0 divided by k!. Even 16! is exactly representable in Float64.
The bound also limits specialization size. Operations borrow and return
independent jets, never retain a reference and never mutate an operand.
Let q = p + 1. The table gives work at fixed width. Copies, moves and
result storage take O(q).

| Construction or operation | Meaning and preconditions | Work |
|---|---|---|
| `J(x)` | Finite constant, all higher coefficients zero | O(q) |
| `J.variable(x)` | x + t, truncated at p | O(q) |
| `J.seeded(x, d)` | x + dt with finite value and direction, including for p = 0 | O(q) |
| `value()` and `coefficient(k)` | Read the constant or a normalized coefficient, 0 ≤ k ≤ p | O(1) |
| `derivative(k)` | Return k! times the coefficient, rejecting invalid k or overflow | O(k + 1) |
| `a + b`, `a - b`, `-a` | Coefficient-wise operations on jets of the same type | O(q) |
| `a * b`, `a / b` | Truncated product, or quotient with nonzero constant denominator | O(q²) |
| `exp()`, `log()`, `sqrt()` | Exponential, natural log and positive square root. Require a strictly positive constant term for the last two. | O(q²) |
| `sincos()` | Sine and cosine in radians as a pair | O(q²) |

At order zero only the primal value remains. Seed several arguments
with different directions and reuse one expression to obtain a
directional derivative. For example, the first derivative of the
product of x + ut and y + vt is uy + xv.

The [recurrences](../src/datastructures/taylor_jet.mojo) retain the
polynomial coefficients through degree p. Terms of higher degree cannot
change a retained coefficient. Multiply by convolution. For division,
equate denominator times output with the numerator. The unknown at
degree k occurs just once, multiplied by the nonzero constant term.
For a square root the corresponding multiplier is twice the positive
root at zero. For y = exp(x), use y′ = x′y. For y = log(x), use xy′ = x′.
The two trigonometric identities are s′ = x′c and c′ = −x′s. In each
case all required lower coefficients are available before computing
degree k. The triangular sums cost O(q²) work and O(q) storage. This
uses the coefficient and convolution model of CLRS, fourth edition,
chapter 30.

### Arrays of points

Implement `JetFunction.evaluate[order, width]` on a user type with a
pure expression that preserves lanes. The [example](../examples/taylor_jet.mojo)
differentiates exp(x) sin(x). `jet_derivatives[p, width, F](points)`
takes a borrowed span and returns a fresh list of p-th derivatives in
input order. Empty input yields an empty list. Full groups use SIMD,
then width one handles the tail. Each group is loaded only when all
its points are live. With n points, outside the expression evaluations
the cost is O(nq + 1) time, O(n) output and O(q) scratch at fixed width.
On failure no partial list escapes.

## Reverse gradient tape

`GradientTape[width=1]()` starts empty. `variable(value)` appends an
independent input, including a constant if its adjoint is unneeded.
`len(tape)` returns the live node count. `value(i)` copies a live primal.
Both queries take O(1). Append methods return a new integer position.
Every operand must be a live index in this tape. Positions carry no
tape identity. A failed append leaves all earlier nodes intact.

| Record | Local partials |
|---|---|
| `add(a,b)` and `sub(a,b)` | (1, 1) and (1, −1) |
| `mul(a,b)` | (b, a), including both edges when the indices coincide |
| `div(a,b)` | (1/b, −(a/b)/b), requiring nonzero b |
| `neg(a)` and `exp(a)` | −1 and exp(a) |
| `log(a)` and `sqrt(a)` | 1/a and 1/(2√a), requiring a > 0 |
| `sin(a)` and `cos(a)` | cos(a) and −sin(a), in radians |
| `unary[Rule](a)` | A pure `UnaryDerivative.evaluate[width]` supplies the value and slope together. It must enforce its own differentiability domain. |

Each node stores a value, at most two parent indices and two local
partials. At fixed width and constant rule cost, recording takes
amortized O(1) time, O(n) on a reallocation of n nodes. Stored indices
survive growth. `rewind(count)` keeps the first count nodes, for
0 ≤ count ≤ n. It takes O(n − count + 1) work and keeps capacity.
Dropped indices are invalid immediately. Future appends may reuse
their numerical values. A tape moves in O(1) and keeps storage
proportional to peak node count plus one.

### Reverse sweeps

`gradient(i)` places a unit seed at live output i. The general
`vjp(outputs, seeds)` requires two spans of equal length and finite
seed vectors. It adds repeated seeds in span order. Empty spans give
all zero adjoints. Both return independent lists in node order.
Unrelated nodes get zero. A sweep borrows the tape and spans without
modification. A failed accumulation discards scratch and a later
sweep can start normally.

The [implementation](../src/datastructures/gradient_tape.mojo) records
only edges to smaller indices. In reverse index order a node has
already received the contributions of every dependent node. Add its
adjoint times each local partial to the corresponding parent, including
both edges of a repeated argument. Induction on this order gives the
chain rule for the entire graph, even when an expression is shared.
See the topological-order argument in CLRS, fourth edition, chapter 20.
For n live nodes and k seeds, work is O(n + k + 1) and result space
O(n), with O(1) extra scratch. Reverse accumulation is serial across
nodes and vectorized across independent points.

See [jet tests](../tests/test_taylor_jet.mojo), [tape tests](../tests/test_gradient_tape.mojo)
and the [wave review](e-series/review-wave12.md).
