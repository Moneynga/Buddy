from sqlalchemy import or_, select

from .models import Block


def has_block_between(session, first_id: int, second_id: int) -> bool:
    pair = or_((Block.user_id == first_id) & (Block.blocked_id == second_id),
               (Block.user_id == second_id) & (Block.blocked_id == first_id))
    return session.scalar(select(Block.id).where(pair).limit(1)) is not None
