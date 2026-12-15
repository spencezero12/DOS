"""Independent zlib fixtures including stored, fixed and dynamic Huffman blocks."""
import struct
import zlib
from pathlib import Path

def chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))

def fixture(width, height, level, strategy):
    raw = bytearray()
    expected = bytearray()
    for y in range(height):
        row = bytearray()
        for x in range(width):
            row.extend((x % 256, y % 256, (x+y) % 256))
        raw.append(0)
        raw.extend(row)
        expected.extend(row)
    z = zlib.compressobj(level, strategy=strategy)
    data = z.compress(raw) + z.flush()
    header = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    result = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', header) + chunk(b'IDAT', data) + chunk(b'IEND', b'')
    Path(f'dist/test{level}.png').write_bytes(result)
    Path(f'dist/test{level}.rgb').write_bytes(expected)

Path('dist').mkdir(exist_ok=True)
fixture(100, 17, 0, zlib.Z_DEFAULT_STRATEGY)
fixture(23, 3, 1, zlib.Z_FIXED)
fixture(200, 110, 9, zlib.Z_DEFAULT_STRATEGY)
