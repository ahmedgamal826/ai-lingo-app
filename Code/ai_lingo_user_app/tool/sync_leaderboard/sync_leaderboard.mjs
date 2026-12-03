/**
 * Trusted leaderboard sync for AI-Lingo (Admin SDK only).
 *
 * Populates public `leaderboard/{uid}` documents from:
 * - Overall: users/{uid}.Points / Quiz / name (excludes role == admin)
 * - Weekly: quizzes/{quizId}/attempts/{uid} scores in the current Mon–Sun week
 *   (same week-boundary convention as LeaderboardService.startOfWeek)
 *
 * Does NOT:
 * - Run inside the Flutter User App
 * - Let learners write their own points
 * - Copy private fields (email, settings) into leaderboard docs
 * - Deploy Cloud Functions
 *
 * Auth:
 *   Set GOOGLE_APPLICATION_CREDENTIALS to a Firebase service-account JSON path,
 *   OR place a file at ./serviceAccount.json (gitignored).
 *
 * Usage:
 *   npm install
 *   npm run dry-run
 *   npm run sync
 */

import { readFileSync, existsSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import admin from 'firebase-admin';

const __dirname = dirname(fileURLToPath(import.meta.url));
const PROJECT_ID = 'ai-lingo-app';
const LEADERBOARD = 'leaderboard';
const USERS = 'users';
const QUIZZES = 'quizzes';

const args = new Set(process.argv.slice(2));
const dryRun = args.has('--dry-run') || args.has('-n');

function loadCredentials() {
  if (process.env.GOOGLE_APPLICATION_CREDENTIALS) {
    return undefined; // Application Default Credentials
  }
  const localPath = join(__dirname, 'serviceAccount.json');
  if (existsSync(localPath)) {
    return JSON.parse(readFileSync(localPath, 'utf8'));
  }
  throw new Error(
    'Missing credentials. Set GOOGLE_APPLICATION_CREDENTIALS or place ' +
      'serviceAccount.json next to this script (never commit that file).',
  );
}

/** Monday 00:00 local → next Monday 00:00 (matches LeaderboardService). */
function startOfWeek(date = new Date()) {
  const day = new Date(date.getFullYear(), date.getMonth(), date.getDate());
  const mondayOffset = day.getDay() === 0 ? 6 : day.getDay() - 1;
  day.setDate(day.getDate() - mondayOffset);
  day.setHours(0, 0, 0, 0);
  return day;
}

function toDate(value) {
  if (!value) return null;
  if (value instanceof Date) return value;
  if (typeof value.toDate === 'function') return value.toDate();
  if (typeof value === 'string' || typeof value === 'number') {
    const d = new Date(value);
    return Number.isNaN(d.getTime()) ? null : d;
  }
  return null;
}

function asInt(value) {
  if (typeof value === 'number' && Number.isFinite(value)) {
    return Math.trunc(value);
  }
  if (typeof value === 'string') {
    const n = Number.parseInt(value.trim(), 10);
    return Number.isFinite(n) ? n : 0;
  }
  return 0;
}

function attemptPoints(data) {
  if (data.adjustedScore != null) return asInt(data.adjustedScore);
  return asInt(data.score);
}

async function main() {
  const credentialJson = loadCredentials();
  if (!admin.apps.length) {
    admin.initializeApp({
      credential: credentialJson
        ? admin.credential.cert(credentialJson)
        : admin.credential.applicationDefault(),
      projectId: PROJECT_ID,
    });
  }

  const db = admin.firestore();
  const weekStart = startOfWeek(new Date());
  const weekEnd = new Date(weekStart);
  weekEnd.setDate(weekEnd.getDate() + 7);

  console.log(`Project: ${PROJECT_ID}`);
  console.log(`Mode: ${dryRun ? 'DRY-RUN (no writes)' : 'WRITE'}`);
  console.log(
    `Week window (local): ${weekStart.toISOString()} → ${weekEnd.toISOString()}`,
  );

  // --- Overall from users ---
  const usersSnap = await db.collection(USERS).get();
  /** @type {Map<string, {displayName: string, totalPoints: number, totalQuizCount: number}>} */
  const byUser = new Map();

  for (const doc of usersSnap.docs) {
    const data = doc.data() || {};
    const role = String(data.role || 'user').trim().toLowerCase();
    if (role === 'admin') continue;

    const displayName =
      String(data.name || '').trim() ||
      String(data.displayName || '').trim() ||
      'Learner';
    byUser.set(doc.id, {
      displayName,
      totalPoints: asInt(data.Points),
      totalQuizCount: asInt(data.Quiz),
      weeklyPoints: 0,
      weeklyQuizCount: 0,
    });
  }

  console.log(`Learners from users/: ${byUser.size}`);

  // --- Weekly (+ consistency check) from attempts ---
  /** @type {Map<string, {lifetimePoints: number, lifetimeQuizzes: number}>} */
  const fromAttempts = new Map();

  const quizzesSnap = await db.collection(QUIZZES).get();
  for (const quizDoc of quizzesSnap.docs) {
    const attemptsSnap = await quizDoc.ref.collection('attempts').get();
    for (const attemptDoc of attemptsSnap.docs) {
      const data = attemptDoc.data() || {};
      if (data.submitted !== true) continue;

      const uid =
        String(data.userId || '').trim() ||
        attemptDoc.id;
      if (!uid || !byUser.has(uid)) continue;

      const points = attemptPoints(data);

      const life = fromAttempts.get(uid) || {
        lifetimePoints: 0,
        lifetimeQuizzes: 0,
      };
      life.lifetimePoints += points;
      life.lifetimeQuizzes += 1;
      fromAttempts.set(uid, life);

      const submittedAt = toDate(data.submittedAt);
      if (
        submittedAt &&
        submittedAt >= weekStart &&
        submittedAt < weekEnd
      ) {
        const row = byUser.get(uid);
        row.weeklyPoints += points;
        row.weeklyQuizCount += 1;
      }
    }
  }

  // Report overall counter vs attempt-sum discrepancies (do not silently overwrite).
  const discrepancies = [];
  for (const [uid, row] of byUser) {
    const attempt = fromAttempts.get(uid);
    if (!attempt) {
      if (row.totalPoints > 0 || row.totalQuizCount > 0) {
        discrepancies.push({
          uid,
          name: row.displayName,
          userPoints: row.totalPoints,
          userQuiz: row.totalQuizCount,
          attemptPoints: 0,
          attemptQuiz: 0,
          note: 'User counters > 0 but no submitted attempts found',
        });
      }
      continue;
    }
    if (
      attempt.lifetimePoints !== row.totalPoints ||
      attempt.lifetimeQuizzes !== row.totalQuizCount
    ) {
      discrepancies.push({
        uid,
        name: row.displayName,
        userPoints: row.totalPoints,
        userQuiz: row.totalQuizCount,
        attemptPoints: attempt.lifetimePoints,
        attemptQuiz: attempt.lifetimeQuizzes,
        note:
          'users.Points/Quiz differ from Σ(adjustedScore??score) / attempt count',
      });
    }
  }

  if (discrepancies.length) {
    console.warn(`\nDiscrepancies reported (${discrepancies.length}):`);
    for (const d of discrepancies) {
      console.warn(
        `  ${d.uid} (${d.name}): users Points=${d.userPoints} Quiz=${d.userQuiz} | ` +
          `attempts Points=${d.attemptPoints} Quiz=${d.attemptQuiz} — ${d.note}`,
      );
    }
    console.warn(
      'Overall leaderboard continues to use users.Points / users.Quiz as requested.\n',
    );
  } else {
    console.log('No Points/Quiz vs attempts discrepancies detected.');
  }

  // --- Write public leaderboard docs ---
  let written = 0;
  let skipped = 0;
  const batchSize = 400;
  let batch = db.batch();
  let ops = 0;

  async function flush() {
    if (ops === 0) return;
    if (!dryRun) await batch.commit();
    batch = db.batch();
    ops = 0;
  }

  for (const [uid, row] of byUser) {
    const hasOverall = row.totalPoints > 0 || row.totalQuizCount > 0;
    const hasWeekly = row.weeklyPoints > 0 || row.weeklyQuizCount > 0;
    if (!hasOverall && !hasWeekly) {
      skipped += 1;
      continue;
    }

    const payload = {
      userId: uid,
      displayName: row.displayName,
      role: 'user',
      totalPoints: row.totalPoints,
      totalQuizCount: row.totalQuizCount,
      weeklyPoints: row.weeklyPoints,
      weeklyQuizCount: row.weeklyQuizCount,
      weekStart: admin.firestore.Timestamp.fromDate(weekStart),
      syncedAt: admin.firestore.FieldValue.serverTimestamp(),
      source: 'trusted_admin_sync',
    };

    // Public ranking fields only — never email / private settings.
    const ref = db.collection(LEADERBOARD).doc(uid);
    if (dryRun) {
      console.log(
        `[dry-run] ${LEADERBOARD}/${uid} → ` +
          `total ${payload.totalPoints}/${payload.totalQuizCount}, ` +
          `weekly ${payload.weeklyPoints}/${payload.weeklyQuizCount}`,
      );
    } else {
      batch.set(ref, payload, { merge: true });
      ops += 1;
      if (ops >= batchSize) await flush();
    }
    written += 1;
  }

  await flush();

  console.log(`\nDone. Docs ${dryRun ? 'would write' : 'written'}: ${written}`);
  console.log(`Skipped (zero overall & weekly): ${skipped}`);
  if (dryRun) {
    console.log('Re-run without --dry-run to populate Firestore.');
  } else {
    console.log(
      'Refresh the Leaderboard screen in the User App to load the new docs.',
    );
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
