/// Stable app-level import for the context-free localization lookup.
///
/// The implementation lives in `core/localization` so `core/` no longer has to
/// import `app/` for user-facing fallback copy. Existing feature imports keep
/// working through this re-export.
library;

export '../../core/localization/l10n.dart' show appL10n;
