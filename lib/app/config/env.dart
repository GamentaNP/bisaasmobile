/// Stable app-level import for the compile-time flavor.
///
/// The implementation lives in `core/config` so infrastructure code does not
/// have to import the composition root. Existing feature imports keep working
/// through this re-export.
library;

export '../../core/config/env.dart';
