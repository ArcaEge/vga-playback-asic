import sys
W, H = 160, 100
B = W // 8
FS = B * H
data = sys.stdin.buffer.read()
out = bytearray()
for f in range(len(data) // FS):
    fr = data[f*FS:(f+1)*FS]
    cur = (fr[0] >> 7) & 1
    n = 0
    for y in range(H):
        for x in range(W):
            b = (fr[y*B + (x >> 3)] >> (7 - (x & 7))) & 1
            if b == cur:
                n += 1
            else:
                while n > 128:
                    out.append((cur << 7) | 127); n -= 128
                out.append((cur << 7) | (n - 1))
                cur, n = b, 1
    while n > 128:
        out.append((cur << 7) | 127); n -= 128
    out.append((cur << 7) | (n - 1))
sys.stdout.buffer.write(out)
sys.stderr.write(f"raw {len(data)} -> rle {len(out)} ({len(out)/len(data):.2f}x)\n")
