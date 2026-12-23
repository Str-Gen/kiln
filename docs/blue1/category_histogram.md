# B20 · category histogram

CategoryHistogram[K] copies a fixed ordered List of unique labels with stable equivalence. Duplicate labels raise. Empty axes accept every fill in the unknown slot. len excludes that slot. index returns len on misses. Subscript reads known bins by zero-based position and raises outside them. unknown reads the extra count. fill adds a UInt64 weight (default one). merge adds counts only for identical ordered axes. Overflow or mismatch raises before mutation. No references escape.

For k labels construction checks k(k−1)/2 pairs and copies k keys into a snapshot sized for the live labels regardless of unused input capacity. Storage is O(k+1) plus key payloads. index and fill scan at most k keys, allowing nonhashable labels. Scalar comparisons can stop early and support arbitrary equality. Merge preflights all keys and counters then adds corresponding bins in O(k+1) with constant scratch. Other reads cost O(1). Tests check Dict frequencies and conservation after merging alternating observations.

[Boost replay and timings](references.md#b20)
