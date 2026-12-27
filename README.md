# Buddy
`backend/` Python API, `app/` Flutter app, `docs/TODO.md` what's missing.

Needs Python 3.11+, Docker Desktop (or your own Postgres) and Flutter.

## Backend (terminal 1)
    cd backend
    docker compose up -d
    python -m venv .venv
    .venv\Scripts\activate        # Mac/Linux: source .venv/bin/activate
    pip install -r requirements.txt
    copy .env.example .env        # Mac/Linux: cp; then edit JWT_SECRET
    uvicorn app.main:app --reload
API docs: http://localhost:8000/docs

Make yourself admin (register in the app first):
    python -m app.make_admin YOUR_USERNAME

## App (terminal 2)
    cd app
    flutter create . --platforms=android,ios,web
    flutter pub get
    flutter run -d chrome
Android emulator: add --dart-define=API=http://10.0.2.2:8000
