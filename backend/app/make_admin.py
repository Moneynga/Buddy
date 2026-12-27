import sys
from sqlalchemy import select
from sqlalchemy.orm import Session
from .core import engine
from .models import User

with Session(engine) as s:
    u = s.scalar(select(User).where(User.username == sys.argv[1].lower()))
    if not u:
        sys.exit("No such user. Register in the app first.")
    u.is_admin = True
    s.commit()
    print("Done. Log in again.")
