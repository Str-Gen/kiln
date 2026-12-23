"""Compute a checksum incrementally or over separate byte records."""

from datastructures import CRC32, CRC, CRCSpec


def main() raises:
    var text = String("123456789")
    var data = text.as_bytes()
    var crc = CRC32()
    crc.update(data[:4])
    crc.update(data[4:])
    print(crc.checksum() == 0xCBF43926)
    comptime CCITT = CRC[CRCSpec[16, 0x1021, 0xFFFF]]
    var parts = CCITT.checksums[4](data, 2)
    for result in parts:
        print(result)
