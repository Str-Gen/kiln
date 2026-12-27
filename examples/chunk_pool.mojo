from datastructures import ChunkPool


def main() raises:
    var buffers = ChunkPool[256, 16]()
    var packet = buffers.acquire(3)
    var bytes = buffers.view(packet)
    bytes[0] = 42
    print("capacity", len(bytes), "tag", bytes[0])
    buffers.release(packet)
    print("released blocks", buffers.release_empty())
