# Incremental Base64

## F413 · Encode across byte windows

`Base64Encoder()` starts empty with the standard alphabet and
padding defined by [RFC 4648 §4](https://www.rfc-editor.org/rfc/rfc4648.html#section-4).
The pinned std.base64.b64encode handles whole messages. This
stream takes disjoint borrowed input and output spans, retains
neither, and never needs the full result size. Copies snapshot
the partial group and any pending output. Construction, copying
and moving take constant time and space. No internal allocation.

- `feed(data, output)` reads and writes prefixes. Advance the input
  by StreamProgress.read and use only StreamProgress.written bytes
  of output. Retry the unread suffix. A zero-sized output consumes
  nothing. Empty input can drain pending output. Positive capacity
  and nonempty input always make progress.
- `finish(output)` ends input, pads any tail and returns the number
  written. Retry with fresh output until `closed()` becomes True.
  Even an empty window starts finishing. Once finishing, feed raises
  ByteStreamError.closed. Repeated finish after closure also raises.
  Empty messages produce nothing.
- Concatenate the three input bytes most significant first, split
  into six-bit indices and emit four ASCII symbols. Zero-fill the
  last group and use two padding bytes for one input byte, one
  padding byte for two. Drain any older output before reading
  another group. This leaves either a partial input group or a
  pending output suffix, never both. Time is O(1+read+written)
  per feed, O(1) per finish and closed query. Scratch is O(1).

## F414 · Decode bounded output

`Base64Decoder()` accepts standard canonical padded Base64.
Use the same disjoint byte windows, snapshot copies, prefix
progress, finish loop, closed query and constant storage as
the encoder. A positive output capacity and nonempty input
make progress or raise. Each call costs O(1+read+written).

Only emit a group after validating all four symbols. Two
sextets followed by two equals signs yield one byte. Three
followed by one yield two. Require zero unused low bits in
the last sextet. After a padded group reject any further
input. Unlike std.base64.b64decode this stream rejects even
ASCII whitespace. Use the stdlib as a control on valid data.

Base64Error reports absolute zero-based offsets. invalid_byte
marks a byte outside the selected alphabet. invalid_padding
marks a misplaced equals sign, an interrupted padding run or
trailing data. noncanonical points to the sextet containing
nonzero discarded bits. These errors include StreamProgress
for the failing call, excluding the byte that triggers the
error. Previously written complete groups remain available.
Reject an unrepresentable running input count with overflow
and the same progress. An unfinished group at finish raises
incomplete at the end offset. Any such failure closes the
decoder. Feed during finishing or either operation after
closure raises closed. Empty input is valid.

## F415 · Choose an alphabet

`Base64Encoder[Base64Alphabet.url]()` and
`Base64Decoder[Base64Alphabet.url]()` use the URL-safe alphabet
of [RFC 4648 §5](https://www.rfc-editor.org/rfc/rfc4648.html#section-5).
The default is Base64Alphabet.standard. Only indices 62 and 63
differ, using hyphen and underscore in place of plus and slash.
Each decoder rejects the other two symbols at their byte offset.
Padding remains required on incomplete groups. All progress,
empty input, ownership, error and complexity rules are unchanged.
