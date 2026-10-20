#!/usr/bin/env python3
"""
Headless Ableton Live patch.
Replaces the original Ableton public-key hex ASCII text inside the
Ableton Live 12 Suite.exe with the R2R public-key hex (crack key).
"""
import os, sys, hashlib

ORIGINAL_PUBKEY = "308201B73082012B06072A8648CE3804013082011E02818100CCEDA998CBC666F0D286113320EA04CB7D1BB66CE8BC2206C10935E45141E478F06965C11AFBA09D40CF9C21E6CE5B12D9AD38E2C8BBD0E4DFFAA6B7291D2FB03203F945C5AEF21B7EC2881471251D2B163D6DD7E9ABE13DA986931FFB468E752CDFAB0808E6AB6470DB748D7FDF8C08CE3ACFB83F6F23875C52279EC985200D02150080D7B38A1A2D8A8C2AA68CCA6DCA178C67C606350281800529D1D9F767D75B7E6D5988DD874E29B1E11F5A68A81D23E945105CFFF5667F25E4E2C527613A020083D7F3E36408A9F4B84D8C8EBB6A4D0A82A92612858314CBC9FC8F256AB51151B4BF9C36F752BBBA5549FB3244B3459BCFE2C2A2FCB10275435BAA6251F6CB59956BF8E9F60344CDE2B33A7C3C318B93EBEAEBF35BF6BB03818500028181009186D92E74C507043C97D8EA69F81D6112EFC4491687F5341F92D6ABA4FC764E0CFBACD9C6D6D53578B1FA888217FF6DBC7CC58094A82CD4C1A8B86BE574579AF96F74056D347A4A151E239D4CD289AF5B89ADC7AA3872FDEADE8653E9E7AD97678D5C04291D8BA4B1775490656D62C7D35B2A6B60DF1D71191B14BE57C28ED6"

R2R_PUBKEY = "308201B73082012C06072A8648CE3804013082011F02818100BAB5A10970F083E266A1252897DAAC1D67374712E79D3DF1BC8C08A3493C6AA9A2FF33BE4513D8B6767AB6AAE2AF6CC9107976FA75FEE134E8B7BE03D78CC64E089C845207D306A6035F172C5B750275F00BD3CA2331B8A59D54FE79393854DD884B8D334D553B38BC5E886C0A2DD0E4EC32F7D88DE1A7C9DF5C424EE7B1CE6D021500C37BE90E3F8E64E03A42CA8D68AD5C83EB47D3A902818100A33C8737F42E2516A1525544E611D71295805CED94D260D5777DB976F6721F52479158E2477EFB0EA6FF30D34D15B23669F0967D29A2C746288EE42C8D91FE4DBE79A73EE8831251A3566864858E589ADCD41C3863EA118FBBCDF34BD64EF0E7AE20B00192709A8346C816B54A51D804A6E06FCE1DA4B043C2B5270D4E4416220381840002818033FD12FD459FE6C5C1BC0991E915F8BF49997716BDE5C3BDF9A096BDCBF7A425EF6A495683CC84F3DAFAB7A1D5CF9F377FDA84C042E47E7C608298C6917A3CAAB40B3C6262559FE699091C5BB6AC8DE01F0A9F887C739FFA3A1A858000F85A1811EC33A2190063341E8C20ABA068B90383F8CA27D30AA89ADF40DE9CE735DEDB"

def main():
    exe = r"C:\ProgramData\Ableton\Live 12 Suite\Program\Ableton Live 12 Suite.exe"
    if not os.path.exists(exe):
        print(f"ERROR: exe not found at {exe}")
        sys.exit(1)

    print(f"Original key len: {len(ORIGINAL_PUBKEY)}")
    print(f"R2R key len:      {len(R2R_PUBKEY)}")
    if len(ORIGINAL_PUBKEY) != len(R2R_PUBKEY):
        print("WARNING: key lengths differ - raw byte replacement must pad")

    # Backup
    bak = exe + ".bak"
    if not os.path.exists(bak):
        with open(exe, "rb") as f:
            data = f.read()
        sha1 = hashlib.sha1(data).hexdigest()
        print(f"Before patch SHA1: {sha1}")
        with open(bak, "wb") as f:
            f.write(data)
        print(f"Backup written: {bak}")
    else:
        with open(exe, "rb") as f:
            data = f.read()

    # The keys may be stored as ASCII hex OR as raw DER bytes.
    # Try ASCII hex text first (this is what the Go patcher does via ReplaceAndCount on string bytes).
    orig_bytes_text = ORIGINAL_PUBKEY.encode("ascii")
    cnt = data.count(orig_bytes_text)
    print(f"ASCII-hex occurrences of original key: {cnt}")

    if cnt > 0:
        new_bytes_text = R2R_PUBKEY.encode("ascii")
        data = data.replace(orig_bytes_text, new_bytes_text)
        print(f"Patched {cnt} ASCII-hex occurrences.")
    else:
        # Fallback: search as raw DER binary
        print("No ASCII-hex key found. Trying raw DER bytes...")
        orig_bin = bytes.fromhex(ORIGINAL_PUBKEY)
        cnt = data.count(orig_bin)
        print(f"Raw-DER occurrences: {cnt}")
        if cnt == 0:
            print("ERROR: original public key NOT found in binary. Cannot patch.")
            print("Maybe different Ableton build - key region differs.")
            sys.exit(1)
        r2r_bin = bytes.fromhex(R2R_PUBKEY)
        if len(orig_bin) != len(r2r_bin):
            print("ERROR: raw keys differ in length; cannot in-place replace.")
            sys.exit(1)
        data = data.replace(orig_bin, r2r_bin)
        print(f"Patched {cnt} raw-DER occurrences.")

    sha2 = hashlib.sha1(data).hexdigest()
    print(f"After patch SHA1:  {sha2}")
    with open(exe, "wb") as f:
        f.write(data)
    print("PATCH WRITTEN OK")

if __name__ == "__main__":
    main()