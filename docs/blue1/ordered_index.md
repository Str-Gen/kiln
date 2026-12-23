# B07 · ordered index

OrderedIndex[K,V] owns unique key/value bindings in insertion order.
insert consumes both inputs and returns false on duplicates without
changing value or order. get returns an Optional copy for copyable values. Other methods also accept move-only values. handle returns a
StableHandle, raising on absence. to_front and to_back take live handles
from this index and raise unchanged on stale or foreign tokens.
remove(key) invalidates that token and returns false on absence.
keys() copies the current order, including [] on empty. No view escapes.
Keys require stable consistent equality and hashing across copies.

A hash directory maps keys to live slots. Index −1 terminates each
end of the doubly linked list. Each link fixes both neighbors or
the head/tail. Relocation validates token identity before detaching
and reinserts even a singleton with two links. Freed slots receive
fresh ArcPointer identities. Duplicate rejection and checked hash
growth precede publication. Reserve failure follows List behavior.
Construction, move, len and relocation are constant time. keys costs
O(n+1) time and output. get and handle take expected O(1), insert and
remove expected amortized O(1) including free-list and slot growth.
Assume uniform hashing. Probes can scan capacity C, a rebuild can
cost O(C+n²), and array growth can move O(P) slots for peak P.
Storage and destruction O(C+P+1) plus externally held tokens.
Include key hashing and copies, value copies on get and destruction.
Scalar links avoid vectorizing dependent lookups. Native tests compare
collections/dict.mojo and List after each edit.

[Boost replay and timings](references.md#b07)
