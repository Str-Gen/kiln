# Build checked endian-aware binary readers and writers

Use the Kiln working agreement below or read prompts/shared.md in the repo.
Default host is blue0. Deliver checked load and store operations on borrowed
byte spans for little- and big-endian integers. Show parsing and updating a
small length-prefixed record in memory. Keep the library independent of
sockets, C++ and the test machines.

- Cover signed and unsigned 16-, 32- and 64-bit values plus a checked
  24-bit field. Use compile-time width and byte order to specialize a small
  API. Reuse the pinned stdlib Endian type where appropriate. Specify sign
  extension, representable ranges, offsets and error behavior. Reject invalid
  stores before touching any byte. Avoid unaligned typed dereferences and
  host-order assumptions.
- Target O(1) work and scratch for each supported fixed width and O(n)
  work for bulk conversion. Check bounds without overflowing offset+width.
  Keep scalar tails in bounds and clarify overlapping buffer semantics.
  Borrow writable spans only for the duration of a store.
- Compare native-width loads directly with Mojo SIMD.from_bytes on fixed
  byte arrays. Check byte_swap identities where applicable. Use independent
  literal wire fixtures and a shift-based model for stores and 24-bit values.
  Round trips alone can hide a reversed implementation. Compare Boost.Endian
  endian_load and endian_store on the common representable domain.
- Test signed extrema, alternating bits, all offsets within a vector width,
  truncated buffers, huge offsets, sentinel guards and rejected 24-bit writes.
  Benchmark single fields separately from large arrays. Evaluate portable
  SIMD byte permutations with lane-local reversal and odd tails. A file of
  golden bytes suffices for cross-host checks. No network service is required.
