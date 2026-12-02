library;

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart';

import 'tables/attempts_table.dart';
import 'tables/calculations_table.dart';
import 'tables/cached_responses_table.dart';
import 'tables/courses_table.dart';
import 'tables/downloads_table.dart';
import 'tables/questions_table.dart';
import 'tables/quiz_attempts_table.dart';
import 'tables/sync_queue_table.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Questions,
    Attempts,
    Courses,
    Calculations,
    SyncQueue,
    QuizAttempts,
    Downloads,
    CachedResponses,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  /// drift_flutter 0.3 throws on web unless a `web:` config is supplied
  /// ("the `web` parameter needs to be set"). Serve `sqlite3.wasm` and
  /// `drift_worker.js` from web/ (see setup instructions in drift docs).
  static QueryExecutor _openConnection() {
    if (kIsWeb) {
      return driftDatabase(
        name: 'bisaas_app',
        web: DriftWebOptions(
          sqlite3Wasm: Uri.parse('sqlite3.wasm'),
          driftWorker: Uri.parse('drift_worker.js'),
        ),
      );
    }
    return driftDatabase(name: 'bisaas_app');
  }

  static AppDatabase? _instance;

  /// Process-wide database — warmed by bootstrap() so the first screen never
  /// blocks on schema creation.
  factory AppDatabase.instance() => _instance ??= AppDatabase();

  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        // v2 new tables (per-attempt header, offline packs).
        await m.createTable(quizAttempts);
        await m.createTable(downloads);

        // Questions changed shape entirely (v1: id PK + title/body;
        // v2: remote_id PK + options JSON). It is a disposable cache —
        // drop and recreate rather than attempt a column-by-column copy.
        await customStatement('DROP TABLE IF EXISTS questions');
        await m.createTable(questions);

        // SyncQueue.idempotency_key gains uniqueness — SQLite cannot
        // ALTER ADD a UNIQUE constraint, so create the index explicitly
        // (nullable column: multiple NULLs are legal in a unique index).
        await customStatement(
          'CREATE UNIQUE INDEX IF NOT EXISTS sync_queue_idempotency_key_uq '
          'ON sync_queue (idempotency_key)',
        );
      }

      if (from < 3) {
        // v3 (security plan W2.2): the plaintext response-body cache is
        // gone. It stored full GET payloads (courses, calculators) on
        // disk unencrypted, and nothing ever read it back — HTTP ETag
        // replay via ApiCacheHeaders is the only cache. Devices that
        // created it under v2 drop it here; fresh installs never had it.
        await customStatement('DROP TABLE IF EXISTS cached_responses');
      }

      if (from < 4) {
        // v4: the response-body cache returns, wired this time.
        //
        // v3 dropped it for two reasons, and only the first was real: it
        // held arbitrary GET payloads on an unencrypted disk, and nothing
        // ever read it back. The replacement it was dropped for — "HTTP
        // ETag replay via ApiCacheHeaders is the only cache" — does not
        // exist on the client, and the server advertises ETags while
        // answering a matching If-None-Match with 200 rather than 304
        // (checked on /syllabi, /quiz/courses, /calculators and
        // /library/categories). So v3 shipped with no cache at all.
        //
        // The new table is written only for public catalog reads, behind an
        // allowlist in ResponseCachePolicy, and is bounded by a byte budget.
        // PII responses are never written.
        await m.createTable(cachedResponses);
      }

      if (from < 5) {
        // v5: sync_queue gains a tenant binding. Rows written before this
        // migration carry no tenant. They are still replayable once the
        // account is known (v6), but never under a different account.
        await customStatement(
          'ALTER TABLE sync_queue ADD COLUMN tenant_id INTEGER NULL',
        );
      }

      if (from < 6) {
        // v6: sync_queue gains an account binding. The queue survives
        // sign-out, and a null tenant is legitimate for a user who has not
        // chosen a workspace yet. The account id is what prevents the next
        // signed-in user from replaying the previous user's calculation.
        await customStatement(
          'ALTER TABLE sync_queue ADD COLUMN account_id INTEGER NULL',
        );
      }
    },
  );
}
