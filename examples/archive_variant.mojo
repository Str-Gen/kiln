from datastructures import (
    ArchiveVariant,
    ArchiveScalar,
    ArchiveReader,
    ArchiveWriter,
)


def main() raises:
    comptime C = ArchiveVariant[ArchiveScalar[.uint8], ArchiveScalar[.int32]]
    var value = C.Value(Int32(-42))
    var w = ArchiveWriter()
    w.put[C](value)
    var r = ArchiveReader(w.bytes())
    var got = r.get[C]()
    if got.isa[Int32]():
        print(got^.unwrap[Int32]())
