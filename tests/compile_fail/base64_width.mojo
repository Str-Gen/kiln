"""A group width must be a supported power of two."""
from datastructures import Base64Encoder


def main():
    print(Base64Encoder[width=3]().closed())
