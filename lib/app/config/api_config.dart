/// Stable app-level import for the canonical API configuration.
///
/// The implementation lives in `core/config` so infrastructure code does not
/// have to import the composition root. Existing feature imports keep working
/// through this re-export.
library;

export '../../core/config/api_config.dart';
