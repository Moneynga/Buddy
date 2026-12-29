import hashlib
import hmac
import secrets

_MAGIC = b"BDYENC1:"


def _derive_keys(secret: str, salt: bytes) -> tuple[bytes, bytes]:
    enc_key = hashlib.sha256(secret.encode("utf-8") + b":enc:" + salt).digest()
    mac_key = hashlib.sha256(secret.encode("utf-8") + b":mac:" + salt).digest()
    return enc_key, mac_key


def _keystream(enc_key: bytes, salt: bytes, length: int) -> bytes:
    out = bytearray()
    counter = 0
    while len(out) < length:
        block = hashlib.sha256(enc_key + salt + counter.to_bytes(4, "big")).digest()
        out.extend(block)
        counter += 1
    return bytes(out[:length])


def encrypt_bytes(data: bytes, secret: str) -> bytes:
    """Encrypts private ID photo bytes with a random salt and HMAC-SHA256 tag."""
    salt = secrets.token_bytes(16)
    enc_key, mac_key = _derive_keys(secret, salt)
    stream = _keystream(enc_key, salt, len(data))
    ciphertext = bytes(a ^ b for a, b in zip(data, stream))
    tag = hmac.new(mac_key, _MAGIC + salt + ciphertext, hashlib.sha256).digest()
    return _MAGIC + salt + tag + ciphertext


def decrypt_bytes(blob: bytes, secret: str) -> bytes:
    """Decrypts private ID photo bytes; passes through legacy unencrypted files."""
    if not blob.startswith(_MAGIC):
        return blob
    offset = len(_MAGIC)
    salt = blob[offset : offset + 16]
    tag = blob[offset + 16 : offset + 48]
    ciphertext = blob[offset + 48 :]
    enc_key, mac_key = _derive_keys(secret, salt)
    expected = hmac.new(mac_key, _MAGIC + salt + ciphertext, hashlib.sha256).digest()
    if not hmac.compare_digest(tag, expected):
        raise ValueError("Corrupted or tampered encrypted file")
    stream = _keystream(enc_key, salt, len(ciphertext))
    return bytes(a ^ b for a, b in zip(ciphertext, stream))
