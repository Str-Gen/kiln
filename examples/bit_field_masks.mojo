from datastructures import bit_field_mask


def main():
    comptime field = bit_field_mask[.uint32, 12, 4]()
    print(field)
