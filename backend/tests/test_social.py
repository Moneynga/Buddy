import unittest

from sqlalchemy import create_engine
from sqlalchemy.orm import Session

from app.models import Base, Block, User
from app.social import has_block_between


class SocialTests(unittest.TestCase):
    def test_block_applies_in_both_directions(self):
        engine = create_engine("sqlite://")
        Base.metadata.create_all(engine)
        try:
            with Session(engine) as session:
                first = User(username="first", password="fixture", location="Lusaka")
                second = User(username="second", password="fixture", location="Lusaka")
                session.add_all([first, second])
                session.flush()
                self.assertFalse(has_block_between(session, first.id, second.id))
                block = Block(user_id=first.id, blocked_id=second.id)
                session.add(block)
                session.flush()
                self.assertTrue(has_block_between(session, first.id, second.id))
                self.assertTrue(has_block_between(session, second.id, first.id))
                session.delete(block)
                session.flush()
                self.assertFalse(has_block_between(session, first.id, second.id))
        finally:
            engine.dispose()
