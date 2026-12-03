# GitHub Actions — manual only

**Policy (effective 2026-12-03):** every workflow in this repository is
**manual-run only**. There are no `push`, `pull_request`, tag or `schedule`
triggers. A commit or merge does **not** start Actions and does **not** spend
minutes.

This is deliberate. The founder pays for Actions minutes, and the client can be
verified locally with the same commands. Run a workflow only when you are
explicitly asked to, or when a release is being cut.

## Workflows

| Workflow | File | How to run |
|---|---|---|
| CI (analyze, tests, coverage, l10n audit, Android + web builds) | `.github/workflows/ci.yml` | Actions → CI → Run workflow, or `gh workflow run CI --repo GamentaNP/bisaasmobile` |
| Mobile Security Gate (gitleaks, OSV, analyze/tests, release artifact scan) | `.github/workflows/mobile-security-gate.yml` | Actions → Mobile Security Gate → Run workflow |
| Device tests (emulator smoke suite) | `.github/workflows/device-tests.yml` | Actions → Device tests → Run workflow |
| Deploy Android (release artifact on request) | `.github/workflows/deploy_android.yml` | Actions → Deploy Android → Run workflow |

All four are currently **disabled** in the repository settings so a stray push
cannot start them. Enable one immediately before an approved run, then disable
it again:

```bash
gh workflow enable CI --repo GamentaNP/bisaasmobile
gh workflow run CI --repo GamentaNP/bisaasmobile
# after the run
gh workflow disable CI --repo GamentaNP/bisaasmobile
```

Replace `CI` with the workflow name for the others.

## What does still run automatically

`Dependabot Updates` remains scheduled weekly. It uses GitHub-managed
Dependabot minutes, not paid Actions minutes, and its pull requests no longer
trigger any workflow (the `pull_request` triggers were removed). If even that
is unwanted, delete `.github/dependabot.yml` or lower its schedule in the
GitHub repository settings.

## Local verification (preferred)

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
flutter test --coverage
dart scripts/coverage_check.dart --min=55
flutter gen-l10n
dart run tool/arb_coverage.dart
python tool/audit_translations.py
flutter build web --release --dart-define=ENV=prod --dart-define-from-file=dart_defines/production.json
flutter build apk --release --dart-define=ENV=prod --dart-define-from-file=dart_defines/production.json
```

Do **not** re-add automatic triggers without the founder's explicit written
approval. CI exists for deliberate verification, not as a default on every
push.
