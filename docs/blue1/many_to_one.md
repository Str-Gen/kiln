# B08 · many to one

ManyToOne[L,R] maps each unique left to one right and permits
several lefts per right. insert and replace consume new pairs and
return false unchanged on duplicate left or missing replacement
target. remove returns false on absence. right copies the mapped value
or raises on absence. lefts returns an owned snapshot in original
insertion order (empty if absent). Replacement retains this order.
Left equality and hashes must agree. Right uses strict weak ordering.
All projections must be stable under copy.

MultiIndex owns each row, validates the unique key before a change,
and preserves tickets on replacement. Rank right keys by value then
a Boolean upper fence. All stored keys use false, so the half-open
range between false and true captures exactly one equivalence class,
even without a successor value. Two tree descents and successor walk
cost O(log(n+2)+k) with O(k+1) output for k matches. Construction,
move and len take O(1), right expected O(1), edits expected amortized
O(log(n+2)) assuming uniform hashes. Probing can be linear, rebuilds
quadratic under collisions. Include projection copies, hashing, comparisons
and payload work. Space O(n+1). Ticket exhaustion and checked growth
raise unchanged. Traversal is scalar due to dependent links. Native
checks rebuild both Dict views from the ordered pair List.

[Boost replay and timings](references.md#b08)
