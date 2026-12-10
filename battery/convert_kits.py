#!/usr/bin/python3
"""Battery 4 のキット (.nbkt) を、SuperCollider の VSTPlugin で読める .vstpreset に変換する。

使い方:  /usr/bin/python3 convert_kits.py [キットのフォルダ]
  省略時は /Users/Shared/Battery 4 Factory Library/Kits。結果は kits フォルダに書き出す。

仕組み: template.vstpreset (Battery 4 の初期状態) に入っている空のプログラムを、.nbkt の中の
プログラムに差し替える。キットからの相対パスになっているサンプルの場所は絶対パスに直す。
"""
import os, struct, sys

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT_KITS = "/Users/Shared/Battery 4 Factory Library/Kits"

u32 = lambda b, o: struct.unpack_from("<I", b, o)[0]
u64 = lambda b, o: struct.unpack_from("<Q", b, o)[0]
H = lambda v: struct.pack("<H", v)
I = lambda v: struct.pack("<I", v)
Q = lambda v: struct.pack("<Q", v)


# --- FastLZ (NI のデータの圧縮形式) ---

def decompress(src):
    out, i, level, first = bytearray(), 0, src[0] >> 5, True
    while i < len(src):
        c = src[i]; i += 1
        if first:
            c &= 31; first = False
        if c < 32:
            out += src[i:i + c + 1]; i += c + 1
            continue
        n, ofs = c >> 5, (c & 31) << 8
        if n == 7:
            while True:
                x = src[i]; i += 1; n += x
                if level == 0 or x != 255:
                    break
        x = src[i]; i += 1; ofs += x
        if level and x == 255 and (c & 31) == 31:
            ofs = 8191 + (src[i] << 8) + src[i + 1]; i += 2
        start = len(out) - ofs - 1
        n += 2
        if ofs + 1 >= n:
            out += out[start:start + n]
        else:
            for k in range(n):
                out.append(out[start + k])
    return bytes(out)


def compress(src):
    out, table, i, lit, n = bytearray(), {}, 0, 0, len(src)

    def literals(a, b):
        while a < b:
            m = min(32, b - a)
            out.append(m - 1); out.extend(src[a:a + m]); a += m

    while i < n:
        key = src[i:i + 3]
        p = table.get(key) if i > 0 and len(key) == 3 else None
        table[key] = i
        if p is None or i - p > 8191:
            i += 1
            continue
        m, limit = 3, min(264, n - i)
        while m < limit and src[p + m] == src[i + m]:
            m += 1
        literals(lit, i)
        ofs, l = i - p - 1, m - 2
        if l < 7:
            out.append(l << 5 | ofs >> 8)
        else:
            out.append(7 << 5 | ofs >> 8); out.append(l - 7)
        out.append(ofs & 255)
        i += m
        lit = i
    literals(lit, n)
    return bytes(out)


# --- NI のコンテナ (hsin) とチャンク ---

def children(b, o):
    """hsin アイテムの子を {種類: 先頭位置} で返す"""
    assert b[o + 12:o + 16] == b"hsin", "hsin アイテムではありません"
    p = o + 40 + u64(b, o + 40)
    count, p, r = u32(b, p + 4), p + 8, {}
    for _ in range(count):
        r[b[p + 4:p + 8], u32(b, p + 8)] = p + 12
        p += 12 + u64(b, p + 12)
    return r


def preset_data(b, o):
    """プリセット本体のアイテムから (位置, 長さ, 展開したデータ) を返す"""
    p = o + 40 + 64
    if b[p + 4] == 1:
        size, csize = struct.unpack_from("<II", b, p + 5)
        d = decompress(b[p + 13:p + 13 + csize])
        assert len(d) == size, "展開に失敗しました"
        return p, 13 + csize, d
    size = u64(b, p + 5)
    return p, 5 + size, b[p + 5:p + 5 + size]


def chunks(d, p, end):
    r = []
    while p < end:
        cid, size = struct.unpack_from("<HI", d, p)
        r.append((cid, d[p + 6:p + 6 + size])); p += 6 + size
    assert p == end, "チャンクの長さが合いません"
    return r


pack = lambda cs: b"".join(H(c) + I(len(x)) + x for c, x in cs)
replace = lambda cs, cid, fn: [(c, fn(x) if c == cid else x) for c, x in cs]


def edit_struct(x, cid, fn):
    """構造体チャンクの子のうち、種類が cid のものを fn で書き換える"""
    a = 7 + u32(x, 3)
    b = a + 4 + u32(x, a)
    kids = pack(replace(chunks(x, b + 4, b + 4 + u32(x, b)), cid, fn))
    return x[:b] + I(len(kids)) + kids


def absolute_files(x, kit_dir):
    """サンプルの一覧の相対パスを絶対パスにする。(新しい一覧, パスのリスト) を返す"""
    version, _, zero, count = struct.unpack_from("<HIII", x, 0)
    assert version == 2 and zero == 0, "未対応のサンプル一覧の形式です"
    p, out, paths = 14, x[:14], []
    for _ in range(count):
        n, p, segs = u32(x, p), p + 4, []
        for _ in range(n):
            t = x[p]; p += 1
            if t == 3:
                segs.append((t, None))
            else:
                l = u32(x, p); segs.append((t, x[p + 4:p + 4 + 2 * l].decode("utf-16le"))); p += 4 + 2 * l
        if segs[0][0] != 1:
            base = [s for s in kit_dir.split("/") if s]
            while segs[0][0] == 3:
                base.pop(); segs.pop(0)
            segs = [(1, "")] + [(2, s) for s in base] + segs
        out += I(len(segs)) + b"".join(bytes([t]) + I(len(s)) + s.encode("utf-16le") for t, s in segs)
        paths.append("/" + "/".join(s for _, s in segs[1:]))
    return out + x[p:], paths


def convert(kit, kit_dir, template):
    root = children(kit, 0)[b"4KIN", 3]
    d = preset_data(kit, children(kit, root)[b"DSIN", 0x74])[2]
    parts = dict(chunks(d, 0xBC, 0xBC + u64(d, 0xB4)))
    program, (files, paths) = parts[0x28], absolute_files(parts[0x4B], kit_dir)

    comp = template[0x30:0x30 + u64(template, u64(template, 40) + 20)]
    outer, emb = 0xD2, 0x13F
    root = children(comp, emb)[b"4KIN", 3]
    item = children(comp, root)[b"DSIN", 0x74]
    pos, length, d = preset_data(comp, item)
    end = 0xBC + u64(d, 0xB4)

    def slot(x):
        (cid, y), = chunks(x, 8, len(x))
        return x[:8] + pack([(cid, edit_struct(y, 0x36, lambda z: z[:4] + program))])

    top = chunks(d, 0xBC, end)
    top = replace(top, 3, lambda x: edit_struct(x, 0x37, slot))
    top = replace(top, 0x4B, lambda x: files)
    body = pack(top)
    new = bytearray(d[:0xBC] + body + d[end:])
    for q in (0, 0x54, 0x7C, 0xB4):
        new[q:q + 8] = Q(u64(d, q) + len(new) - len(d))
    z = compress(bytes(new))
    data = I(1) + b"\1" + I(len(new)) + I(len(z)) + z
    out = bytearray(comp[:pos] + data + comp[pos + length:])
    for q in (0, outer, outer + 40, outer + 60, emb, root, item, item + 40, item + 60):
        out[q:q + 8] = Q(u64(comp, q) + len(out) - len(comp))
    n = 0x30 + len(out)
    return (template[:40] + Q(n) + bytes(out) + b"List" + I(2)
            + b"Comp" + Q(0x30) + Q(len(out)) + b"Cont" + Q(n) + Q(0)), paths


def main():
    src = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else DEFAULT_KITS)
    dest = os.path.join(HERE, "kits")
    os.makedirs(dest, exist_ok=True)
    with open(os.path.join(HERE, "template.vstpreset"), "rb") as f:
        template = f.read()
    done = failed = 0
    for name in sorted(os.listdir(src)):
        if not name.endswith(".nbkt"):
            continue
        try:
            with open(os.path.join(src, name), "rb") as f:
                data, paths = convert(f.read(), src, template)
        except Exception as e:
            failed += 1
            print("変換できません: %s (%s)" % (name, e))
            continue
        missing = [p for p in paths if not os.path.exists(p)]
        if missing:
            print("サンプルがありません: %s (%d 個, 例 %s)" % (name, len(missing), missing[0]))
        with open(os.path.join(dest, name[:-5] + ".vstpreset"), "wb") as f:
            f.write(data)
        done += 1
    print("変換: %d キット, 失敗: %d" % (done, failed))


if __name__ == "__main__":
    main()
