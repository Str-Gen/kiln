# Logistic and log-space transforms

All operations use Float64 and natural logarithms. Batch functions
read immutable spans and return fresh lists of the same length.
The two inputs of `logaddexp_many` can alias. Choose width 1
(default), 2, 4 or 8. Empty elementwise inputs produce empty lists.

| Scalar | Batch | Example |
|---|---|---|
| `logistic_sigmoid(x)` | `logistic_sigmoid_many[width](xs)` | [Saturated values](../examples/logistic_sigmoid.mojo) |
| `logistic_sigmoid_prime(x)` | `logistic_sigmoid_prime_many[width](xs)` | [Tail slopes](../examples/logistic_sigmoid.mojo) |
| `logit(p)` | `logit_many[width](ps)` | [Probabilities](../examples/logit.mojo) |
| `logaddexp(a, b)` | `logaddexp_many[width](a, b)` | [Sum of two exponentials](../examples/logaddexp.mojo) |

`logsumexp[width](xs)` reduces a span to one value. For example,
the [three-score client](../examples/logsumexp.mojo) obtains a
finite answer even though each individual exponential would
underflow. A reduction makes two passes with O(width) scratch.
Batch calls cost O(n) work and O(n) output space. Scalar calls
take constant time and space. No references escape.

## Limits

Sigmoid maps log odds to a probability. It gives zero at negative
infinity and one at positive infinity. Its derivative is zero at
either infinity. A large positive input can still have a positive
derivative after its probability has rounded to one.

Logit inverts this map on the closed interval [0,1], with infinite
results at zero and one. A positive subnormal probability has finite
log odds. Round trips lose information when the initial transform
rounds to an endpoint.

The logarithm of zero is negative infinity. It acts as the identity
of `logaddexp` and is the result for an empty or all-negative-infinity
reduction. Positive infinity dominates any number of finite terms.
Any NaN raises `SpecialFunctionError.nonfinite_argument(i)`, including
one after a positive infinity. Logit rejects infinite arguments with
the same error and uses `domain(i)` for finite arguments outside
[0,1]. Positions are zero-based, with zero for scalar inputs.
A pairwise length mismatch takes precedence. No partial result is
returned. Reduction order can change low bits.

[Equations, exceptional values and measurements](e-series/review-wave53.md)
