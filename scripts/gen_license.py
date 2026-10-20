#!/usr/bin/env python3
"""
Ableton Live headless license (.auz) generator.
Replicates rufoa/ableton kg.py using the Team R2R signing key.
Usage: python gen_license.py <HWID> [--version 12] [--edition Suite] [--out Authorize.auz]
HWID format: 1111-1111-1111-1111-1111-1111 (or without dashes)
"""
import argparse, itertools, re, enum
from random import randint

from cryptography.hazmat.backends import default_backend
from cryptography.hazmat.primitives.asymmetric import dsa
from cryptography.hazmat.primitives.asymmetric.utils import decode_dss_signature
from cryptography.hazmat.primitives.hashes import SHA1

class Edition(enum.StrEnum):
    Lite = "Lite"; Intro = "Intro"; Standard = "Standard"; Suite = "Suite"

def parse_hwid(s):
    s = s.upper().replace("-", "")
    if re.fullmatch(r"[0-9A-F]{24}", s):
        return "-".join(s[i:i+4] for i in range(0, 24, 4))
    raise ValueError("Bad HWID: " + s)

def construct_key(p, q, g, y, x):
    params = dsa.DSAParameterNumbers(p, q, g)
    pub = dsa.DSAPublicNumbers(y, params)
    return dsa.DSAPrivateNumbers(x, pub).private_key(backend=default_backend())

def sign(k, m):
    assert k.key_size == 1024
    sig = k.sign(m.encode(), SHA1())
    r, s = decode_dss_signature(sig)
    return "{:040X}{:040X}".format(r, s)

def fix_group_checksum(group_number, n):
    checksum = (n >> 4 & 0xf) ^ (n >> 5 & 0x8) ^ (n >> 9 & 0x7) ^ (n >> 11 & 0xe) ^ (n >> 15 & 0x1) ^ group_number
    return n & 0xfff0 | checksum

def overall_checksum(groups):
    r = 0
    for i in range(20):
        g, digit = divmod(i, 4)
        v = groups[g] >> (digit * 8) & 0xff
        r ^= v << 8
        for _ in range(8):
            r <<= 1
            if r & 0x10000:
                r ^= 0x8005
    return r & 0xffff

def random_serial():
    groups = [randint(0x3000, 0x3fff), randint(0, 0xffff), randint(0, 0xffff),
              randint(0, 0xffff), randint(0, 0xffff)]
    for i in range(5):
        groups[i] = fix_group_checksum(i, groups[i])
    d = overall_checksum(groups)
    return "{:04X}-{:04X}-{:04X}-{:04X}-{:04X}-{:04X}".format(*groups, d)

def generate_single(k, id1, id2, hwid):
    f = "{},{:02X},{:02X},Standard,{}"
    serial = random_serial()
    msg = f.format(serial, id1, id2, hwid)
    sig = sign(k, msg)
    return f.format(serial, id1, id2, sig)

def generate_all(k, edition, version, hwid):
    id1 = None
    if version >= 9:
        match edition:
            case Edition.Lite: id1 = 4
            case Edition.Intro: id1 = 3
            case Edition.Standard: id1 = 0
            case Edition.Suite: id1 = 2
        addons = itertools.chain(range(0x40, 0xFF+1), range(0x8000, 0x80FF+1))
    else:
        match edition:
            case Edition.Intro: id1 = 3; addons = range(0)
            case Edition.Standard: id1 = 0; addons = range(0x40, 0x86+1)
            case Edition.Suite: id1 = 0; addons = range(0x40, 0xFF+1)
    if id1 is None: raise ValueError("edition/version combo unsupported")
    yield generate_single(k, id1, version << 4, hwid)
    for i in addons:
        yield generate_single(k, i, 0x10, hwid)

# Team R2R DSA-1024 private key
team_r2r_key = construct_key(
    p=0xbab5a10970f083e266a1252897daac1d67374712e79d3df1bc8c08a3493c6aa9a2ff33be4513d8b6767ab6aae2af6cc9107976fa75fee134e8b7be03d78cc64e089c845207d306a6035f172c5b750275f00bd3ca2331b8a59d54fe79393854dd884b8d334d553b38bc5e886c0a2dd0e4ec32f7d88de1a7c9df5c424ee7b1ce6d,
    q=0xc37be90e3f8e64e03a42ca8d68ad5c83eb47d3a9,
    g=0xa33c8737f42e2516a1525544e611d71295805ced94d260d5777db976f6721f52479158e2477efb0ea6ff30d34d15b23669f0967d29a2c746288ee42c8d91fe4dbe79a73ee8831251a3566864858e589adcd41c3863ea118fbbcdf34bd64ef0e7ae20b00192709a8346c816b54a51d804a6e06fce1da4b043c2b5270d4e441622,
    y=0x33fd12fd459fe6c5c1bc0991e915f8bf49997716bde5c3bdf9a096bdcbf7a425ef6a495683cc84f3dafab7a1d5cf9f377fda84c042e47e7c608298c6917a3caab40b3c6262559fe699091c5bb6ac8de01f0a9f887c739ffa3a1a858000f85a1811ec33a2190063341e8c20aba068b90383f8ca27d30aa89adf40de9ce735dedb,
    x=0xc369ea757b46484d1df3819cc4183f6f9a9bcf3c
)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("hwid")
    ap.add_argument("--version", type=int, default=12)
    ap.add_argument("--edition", default="Suite")
    ap.add_argument("--out", default="Authorize.auz")
    args = ap.parse_args()
    hwid = parse_hwid(args.hwid)
    edition = Edition[args.edition.capitalize()]
    lines = generate_all(team_r2r_key, edition, args.version, hwid)
    with open(args.out, "w", newline="\n") as f:
        f.write("\n".join(lines))
    print(f"License written to {args.out} for HWID {hwid} ({edition}, v{args.version})")
    print(f"Lines: {len(lines)}")

if __name__ == "__main__":
    main()