import unittest
from fastapi import HTTPException
from sqlalchemy import create_engine
from sqlalchemy.orm import Session

from app.core import (
    AUDIENCE_ADMIN,
    AUDIENCE_MOBILE,
    AUDIENCE_SELLER_WEB,
    decode_token,
    hasher,
    token,
)
from app.crypto import decrypt_bytes, encrypt_bytes
from app.models import Base, StaffAccount, User


class IsolationTests(unittest.TestCase):
    def setUp(self):
        self.engine = create_engine("sqlite://")
        Base.metadata.create_all(self.engine)
        self.session = Session(self.engine)

    def tearDown(self):
        self.session.close()
        self.engine.dispose()

    def test_token_audience_isolation(self):
        mobile_tok = token(1, audience=AUDIENCE_MOBILE)
        seller_tok = token(1, audience=AUDIENCE_SELLER_WEB)
        admin_tok = token(1, audience=AUDIENCE_ADMIN)

        self.assertEqual(decode_token(mobile_tok, AUDIENCE_MOBILE), 1)
        self.assertEqual(decode_token(seller_tok, AUDIENCE_SELLER_WEB), 1)
        self.assertEqual(decode_token(admin_tok, AUDIENCE_ADMIN), 1)

        with self.assertRaises(HTTPException):
            decode_token(mobile_tok, AUDIENCE_ADMIN)
        with self.assertRaises(HTTPException):
            decode_token(seller_tok, AUDIENCE_MOBILE)
        with self.assertRaises(HTTPException):
            decode_token(admin_tok, AUDIENCE_SELLER_WEB)

    def test_staff_and_marketplace_accounts_isolated(self):
        s = self.session
        u = User(username="market_user", password=hasher.hash("password123"), location="Lusaka", is_admin=True)
        st = StaffAccount(username="staff_mod", password=hasher.hash("staffpass123"), role="admin", active=True)
        s.add_all([u, st])
        s.commit()

        self.assertIsNone(s.query(StaffAccount).filter_by(username="market_user").first())
        self.assertIsNone(s.query(User).filter_by(username="staff_mod").first())

    def test_private_id_encryption_roundtrip(self):
        secret = "test-jwt-secret-key-for-buddy"
        raw = b"\xff\xd8\xff\xe0\x00\x10JFIF_SAMPLE_NRC_BYTES"
        encrypted = encrypt_bytes(raw, secret)
        self.assertNotEqual(encrypted, raw)
        self.assertTrue(encrypted.startswith(b"BDYENC1:"))
        self.assertEqual(decrypt_bytes(encrypted, secret), raw)

        with self.assertRaises(ValueError):
            decrypt_bytes(encrypted[:-1] + bytes([encrypted[-1] ^ 0xFF]), secret)


if __name__ == "__main__":
    unittest.main()
