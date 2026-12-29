import sys
from sqlalchemy import select
from sqlalchemy.orm import Session
from .core import engine, hasher
from .models import Base, StaffAccount

Base.metadata.create_all(engine)


def main():
    if len(sys.argv) < 3:
        print("Usage: python -m app.make_staff <username> <password> [email]")
        sys.exit(1)
    username = sys.argv[1].strip().lower()
    password = sys.argv[2]
    email = sys.argv[3].strip().lower() if len(sys.argv) > 3 else None

    with Session(engine) as s:
        existing = s.scalar(select(StaffAccount).where(StaffAccount.username == username))
        if existing:
            existing.password = hasher.hash(password)
            existing.active = True
            if email:
                existing.email = email
            s.commit()
            print(f"Updated staff account: {username}")
        else:
            s.add(StaffAccount(username=username, email=email, password=hasher.hash(password), role="admin", active=True))
            s.commit()
            print(f"Created staff account: {username}")


if __name__ == "__main__":
    main()
