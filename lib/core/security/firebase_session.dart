/// Firebase keeps its own session, separate from the Laravel PAT.
///
/// `signInWithCustomToken` establishes a Firebase session whose `uid` is the
/// Laravel user id and which survives app restarts through its own refresh
/// token. Clearing the Laravel credential without clearing it leaves the
/// device authenticated to Realtime Database as the previous user — wrong on a
/// shared device, and a stale `auth.uid` for whoever signs in next.
library;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

/// Ends the Firebase session that a battle established, if any.
abstract final class FirebaseSession {
  /// Best-effort by design: a dev build without `google-services.json` has no
  /// Firebase app, and a failure here must never block the local sign-out that
  /// already succeeded. The Laravel PAT is the credential that matters; the
  /// Firebase session is the realtime view's copy of it.
  static Future<void> clear() async {
    try {
      if (Firebase.apps.isEmpty) return;
      await FirebaseAuth.instance.signOut();
    } on Object {
      // Intentionally swallowed — see the doc comment.
    }
  }
}
