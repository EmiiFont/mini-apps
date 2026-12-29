#!/usr/bin/env python3
"""Generate an App Store Connect API JWT (ES256) using openssl for signing.
Usage: jwt.py <key.p8 path> <key_id> <issuer_id>"""
import base64, json, subprocess, sys, time

key_path, key_id, issuer = sys.argv[1], sys.argv[2], sys.argv[3]

def b64(d):
    return base64.urlsafe_b64encode(d).rstrip(b"=")

header = b64(json.dumps({"alg": "ES256", "kid": key_id, "typ": "JWT"}, separators=(",", ":")).encode())
payload = b64(json.dumps({
    "iss": issuer,
    "iat": int(time.time()),
    "exp": int(time.time()) + 1200,
    "aud": "appstoreconnect-v1",
}, separators=(",", ":")).encode())

si = header + b"." + payload
der = subprocess.run(
    ["openssl", "dgst", "-sha256", "-sign", key_path],
    input=si, capture_output=True, check=True
).stdout

def der_to_raw(sig):
    assert sig[0] == 0x30
    i = 2
    assert sig[i] == 0x02; rl = sig[i + 1]; r = sig[i + 2:i + 2 + rl]
    i += 2 + rl
    assert sig[i] == 0x02; sl = sig[i + 1]; s = sig[i + 2:i + 2 + sl]
    return r.lstrip(b"\x00").rjust(32, b"\x00") + s.lstrip(b"\x00").rjust(32, b"\x00")

print((si + b"." + b64(der_to_raw(der))).decode())
