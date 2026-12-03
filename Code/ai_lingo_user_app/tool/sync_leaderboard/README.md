# Optional Leaderboard Reconcile (Admin SDK)

**Normal app operation does NOT require npm.**

The Flutter User App now upserts public `leaderboard/{uid}` documents when a
learner registers (zero stub) and when they submit a weekly quiz (same
transaction as `users.Points` / `Quiz`).

This Node script is an **optional** Admin SDK reconcile tool for admins who
need to repair drift (for example after manual score adjustments). It is not
part of the runtime path and must not be required for learners.

## Security notes

- Client writes are limited to the **signed-in user’s own** `leaderboard/{uid}`.
- Trust level matches existing client `users.Points` increments — not
  server-validated scoring.
- Never open `users` collection list reads to all learners (email/settings leak).
- See `firestore.rules.example` for Console rule guidance.

## Optional usage

```bash
cd Code/ai_lingo_user_app/tool/sync_leaderboard
npm install
# serviceAccount.json or GOOGLE_APPLICATION_CREDENTIALS
npm run dry-run
npm run sync
```

Do not commit `serviceAccount.json`.
