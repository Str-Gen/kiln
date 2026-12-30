# Strassen's matrix multiplication

[Implementation](../src/datastructures/strassen.mojo) ·
[native tests](../tests/test_strassen.mojo) ·
[example](../examples/strassen.mojo)

Run `pixi run test-strassen` and `pixi run example-strassen`.

`strassen[width](a,b)` multiplies m×k by k×n
[matrix views](dense-matrix.md#c45--borrowed-matrix-views) of Float64 and
returns an owned row-major list. Validation, errors, aliasing and the
widths 1, 2, 4 and 8 are those of
[`matmul`](dense-matrix.md#c46--dense-matrix-multiplication). Keep `matmul`
as the default. It has an ordered reduction and an error bound for each
entry. Choose `strassen` for large inputs of similar magnitude.

```mojo
from datastructures import MatrixView, strassen

var c = strassen[4](MatrixView(Span(x), m, k), MatrixView(Span(y), k, n))
```

## Method

Use the seven products of CLRS, *Introduction to Algorithms*, fourth
edition, section 4.2. While min(m,k,n) exceeds 128, halve all three
dimensions, rounding up. After r halvings, pad each dimension with zeros
to a multiple of 2ʳ once and copy both inputs. The padding adds less than
one part in 64 to each dimension. Each level forms at most one sum of
blocks per operand, multiplies them recursively and adds the product to
one or two output blocks. Blocks at the last level use the panels of
`matmul`. With r = 0, call `matmul` directly.

Let d = min(m,k,n), so 2ʳ is Θ(d) for large d. The last level multiplies
7ʳ blocks of mnk/8ʳ products each, or mnk(7/8)ʳ in total. The additions
at level i cost O((7/4)ⁱ(mk+kn+mn)). Their sum is dominated by the last
level and by O(mnk(7/8)ʳ) again, since mk+kn+mn ≤ 3mnk/d. Worst-case time
is therefore O(1+mnk·d^(log₂7−3)), which is O(n^log₂7), about n^2.81, for
square inputs. One frame per level holds two sums and a product. Their
sizes shrink by four, so scratch is O(1+mk+kn+mn) besides the output.
Recursion has depth r.

## Rounding

Let u = 2⁻⁵³ and let α and β be the largest magnitudes in A and B. Let
k₀ ≤ 128 be the padded inner size of the last blocks. Without overflow or
underflow, each entry of the computed product satisfies

    |Ĉ − C| ≤ 12ʳ (k₀² + 5k₀) u α β + O(u²).

The factor 12 comes from the largest magnitudes of the operand sums in
one output block. For C₁₁ = P₅+P₄−P₂+P₆ they are 2·2 + 1·2 + 2·1 + 2·2.
Rounding the sums at a level with inner size k adds less than 23kuαβ.
Solving E(k) = 12E(k/2)+23k from E(k₀) = k₀² gives the bound. It has the
form of Higham, *Accuracy and Stability of Numerical Algorithms*, chapter
on fast matrix multiplication.

`matmul` instead has |Ĉ − C| ≤ k u |A||B| + O(u²) in each entry, at
most k² u α β. The bound here grows faster, about k^3.58, and is relative to
the largest entries of the whole matrices. A small result beside large
entries can lose every digit. With A = diag(2⁶⁰,…,1,…) and B = I the test
shows an entry that should be 1 and comes out as 0.

Integer inputs give exact results, equal to `matmul`, while every
intermediate sum stays within 2⁵³. An operand grows by at most 2ʳ and a
sum of products by a further constant per level. An intermediate overflow
raises `arithmetic_failure()` even if the exact product is finite.

## Checks

Compare all shapes up to 9×9×9 at one to four levels with integer sums,
and shapes on both sides of 128 and 256 at every width. Also check
strided, reversed, transposed and aliased inputs, the rounding bound,
equality with `matmul` at the cutoff, overflow and empty shapes.

The cutoff was chosen from single `-O3` runs on one Linux machine. At
width 1, 129×129×129 took about as long as `matmul` and 1024×1024×1024
took 0.6 to 0.9 of its time. At widths 4 and 8 the break-even size was near
384, with up to 1.4 times the time of `matmul` just above the cutoff and
about 0.65 to 0.75 at 1024.
