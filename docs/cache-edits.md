# Editing live LRU caches

Extend the [count limit](blue1/lru_cache.md) and
[weight budget](blue1/weighted_lru_cache.md) with owned results.
Keep the original key, value and, for WeightedEntry, UInt64 charge.
End all peek borrows from the owner before editing. Results can
outlive the cache and its recycled slots. Use stable equality and
hashing. Bounds assume constant hash, equality and transfer costs.
P denotes peak slot population. Both owners retain O(P+1) storage,
including after draining.

## F405 · Remove a binding

`cache.remove(key)` borrows the key and returns an optional
CacheEntry or WeightedEntry, including move-only values.
On a miss, including in an empty cache, return None unchanged.
A hit unlinks exactly that binding, preserving the relative
order and charges of survivors. Subtract its charge once on a
weighted hit, even at the maximum UInt64 total. Never promote
a neighbor or alter the limit. The directory finds the slot,
the linked order supplies its two neighbors, and the same slot
joins the free list. Expected amortized O(1), worst O(P+1)
including adversarial probing and free-list growth. Use O(1)
scratch aside from the retained storage and its growth.

## F406 · Evict the oldest entry

`cache.pop_lru()` transfers the least recent live entry,
returning None unchanged on empty. A zero-weight head is
still an entry. Preserve the limit and the relative order of
all other keys. End borrows first. The head index selects
the slot directly. The same unlinking, charge, ownership,
space and time bounds as keyed removal apply. In particular
this operation changes no remaining value and performs no
key copy beyond the independent directory's original copy.

## F407 · Change the count limit

`cache.set_capacity(limit)` on LRUCache rejects a negative Int
without any change. Otherwise install the limit and transfer the
oldest max(0,n−limit) entries in order into a List. Limit zero
empties the cache. Empty input, unchanged limits and growth yield
an empty List. Growing reserves no slots. The new limit governs
future writes. End borrows first. Taking exactly the excess from
the head leaves the most recent min(n,limit) entries in order.
Reserve exactly the excess in the output. For k victims use
O(k+1) output, expected amortized O(k+1) time and worst
O(1+k(P+1)) including collisions and growth of the free list.

For a named List of move-only entries use `for e in victims^:`
to consume it or borrow `victims[i]` by index to retain it. On
Mojo 1.3 the List's ordinary borrowed iterator requires Copyable
even for `for ref`. Iterating the fresh result directly uses
the owning iterator.

## F408 · Change the weight budget

`cache.set_budget(budget)` installs any UInt64 budget on
WeightedLRUCache. Transfer the shortest prefix of least recent
entries that brings the total within the new budget, in order.
Return an empty List on an empty cache or whenever the total
already fits. At zero budget all zero-weight entries after the
last charged entry survive. Older zero-weight entries in the
removed prefix are returned too. Later puts use the new budget.
End borrows first. Each step removes the head and debits exactly
its stored weight. This cannot underflow. While a violation
remains there must be a charged entry and thus a head. The
first valid total proves minimality. With k victims use O(k+1)
output space, expected amortized O(k+1) time and worst
O(1+k(P+1)) time. Growing the budget preallocates nothing.
