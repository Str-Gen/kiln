from datastructures import checked_multiply_add


def main() raises:
    # Linear offsets into rows with a stride of 2^64 bytes.
    var rows = SIMD[.uint128, 2](3, 5)
    var stride = SIMD[.uint128, 2](UInt128(1) << 64)
    print(checked_multiply_add(rows, stride, SIMD[.uint128, 2](25)))
