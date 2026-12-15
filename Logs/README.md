# Logs

Debug and diagnostic output lives here. **This folder is git-ignored.**

Why it sits outside `7-wonders/`: anything under `res://` is packed into the
exported game. Logs must never ship.

- Runtime logs written by the game go to `user://logs/`
  (Windows: `%APPDATA%\Godot\app_userdata\7 Wonders\logs\`).
- Logs produced while debugging — headless test output, import traces,
  profiling dumps — go here.

Naming: `YYYY-MM-DD_<topic>.log`, e.g. `2026-09-21_scoring-tests.log`.
