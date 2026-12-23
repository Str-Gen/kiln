# B19 · variable histogram

VariableHistogram copies B+1 strictly increasing finite Float64
edges defining B≥1 half-open bins. Invalid axes raise. index returns
−1 below the first edge, B at or above the last edge and for NaN,
otherwise the bin number. Infinities follow their respective flows.
fill(x,count=1) adds UInt64 weight, raising before overflow. len
excludes flows. Indexing reads regular bins only and raises on invalid
indices. underflow and overflow read the extra counts. No views escape.

Upper bound maintains a discarded prefix of edges ≤ x and suffix > x for ordered values. For NaN all comparisons fail and the prefix grows to the end. Scalar halving takes O(log bins) comparisons with dependent loads. List stores the owned edge copy and one count per bin plus flows. Tests use Counter and a linear scan including adjacent representable values.

[Boost replay and timings](references.md#b19)
