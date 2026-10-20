#!/usr/bin/env python3
"""Parse PE import tables of Ableton exe and check dependencies resolve."""
import struct, os, sys
try:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
except Exception:
    pass

exe = r"C:\ProgramData\Ableton\Live 12 Suite\Program\Ableton Live 12 Suite.exe"
data = open(exe, "rb").read()
pe = struct.unpack_from("<I", data, 0x3C)[0]
print("PE sig at", pe, hex(pe), "=", data[pe:pe+4])
machine = struct.unpack_from("<H", data, pe+4)[0]
print("Machine: 0x%X" % machine)
numSec = struct.unpack_from("<H", data, pe+6)[0]
optOff = pe + 24
magic = struct.unpack_from("<H", data, optOff)[0]
is64 = (magic == 0x20B)
print("Optional magic: 0x%X is64=%s" % (magic, is64))
optSize = struct.unpack_from("<H", data, optOff+16)[0]

# Data directories: start offset in optional header
# PE32+: 112, PE32: 96; each entry 8 bytes (RVA, Size)
ddStart = optOff + (112 if is64 else 96)
expRVA = struct.unpack_from("<I", data, ddStart+0)[0]
impRVA = struct.unpack_from("<I", data, ddStart+8)[0]
impSize = struct.unpack_from("<I", data, ddStart+12)[0]
print("Export RVA: 0x%X  Import RVA: 0x%X size %d" % (expRVA, impRVA, impSize))

secTab = optOff + optSize
sections = []
for i in range(numSec):
    o = secTab + i*40
    name = data[o:o+8].rstrip(b"\0").decode("ascii", "replace").replace("\ufffd", "?")
    vsz = struct.unpack_from("<I", data, o+8)[0]
    vaddr = struct.unpack_from("<I", data, o+12)[0]
    rawsz = struct.unpack_from("<I", data, o+16)[0]
    rawptr = struct.unpack_from("<I", data, o+20)[0]
    sections.append((name, vaddr, vsz, rawptr, rawsz))
    print("  sec %-8s VA=0x%08X VSize=%d Raw=0x%08X RSize=%d" % (name, vaddr, vsz, rawptr, rawsz))

def rva2off(rva):
    for name, vaddr, vsz, rawptr, rawsz in sections:
        end = vaddr + max(vsz, rawsz)
        if vaddr <= rva < end:
            return rawptr + (rva - vaddr)
    return None

def cstr(off):
    end = data.index(b"\0", off)
    return data[off:end].decode("ascii", "replace")

imports = []
if impRVA:
    off = rva2off(impRVA)
    print("Import table raw offset: %r" % (hex(off) if off else off))
    if off is not None and off < len(data):
        guard = 0
        while off + 20 <= len(data) and guard < 1000:
            guard += 1
            # IMAGE_IMPORT_DESCRIPTOR: 20 bytes; FILENames at offset 12
            nameRVA = struct.unpack_from("<I", data, off+12)[0]
            origFirstThunk = struct.unpack_from("<I", data, off)[0]
            timeDate = struct.unpack_from("<I", data, off+4)[0]
            firstThunk = struct.unpack_from("<I", data, off+16)[0]
            if nameRVA == 0 and firstThunk == 0 and origFirstThunk == 0:
                break
            noff = rva2off(nameRVA)
            if noff is None or noff >= len(data):
                print("  (bad name RVA 0x%X  skipping)" % nameRVA)
                off += 20
                continue
            dll = cstr(noff)
            imports.append(dll)
            off += 20

print("\nImported DLLs (%d):" % len(imports))
syspaths = [r'C:\WINDOWS\System32', r'C:\WINDOWS', r'C:\WINDOWS\SysWOW64']
missing = []
for dll in imports:
    loc = None
    for base in syspaths + [os.path.dirname(exe)]:
        p = os.path.join(base, dll)
        if os.path.exists(p):
            loc = p; break
    if loc:
        print("  OK   %s" % dll)
    else:
        missing.append(dll)
        print("  MISS %s" % dll)
print("\nMissing from standard search: ", missing if missing else "none")