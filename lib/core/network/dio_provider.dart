/// Riverpod seam for the app's single Dio instance.
///
/// Lives in `core/` so core providers (consent, ads) do not have to import the
/// composition root. `app/providers.dart` re-exports it for feature code.
library;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'dio_client.dart';

final dioProvider = Provider<Dio>((ref) {
  if (!DioClient.isInitialized) {
    throw StateError('DioClient not init - see bootstrap.dart');
  }
  return DioClient.instance.dio;
});
