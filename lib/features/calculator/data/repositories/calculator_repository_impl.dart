import '../../../../core/logging/app_logger.dart';
import '../../../../core/security/tenant_store.dart';
import '../../../../core/sync/sync_queue.dart';
import '../../domain/entities/calculator.dart';
import '../../domain/entities/calculator_assistant.dart';
import '../../domain/repositories/calculator_repository.dart';
import '../datasources/calculator_remote_data_source.dart';

class CalculatorRepositoryImpl implements CalculatorRepository {
  CalculatorRepositoryImpl(
    this._remote, {
    SyncQueueService? queue,
    Future<int?> Function()? tenantReader,
    Future<int?> Function()? accountReader,
  }) : _queue = queue,
       _tenantReader = tenantReader ?? TenantStore.shared.read,
       _accountReader = accountReader ?? (() async => null);

  final CalculatorRemoteDataSource _remote;

  /// Optional so tests and the calculator-only paths can construct this without a
  /// database. When absent, a calculation simply is not snapshotted — the
  /// result still computes, which is the part the user is waiting on.
  final SyncQueueService? _queue;

  /// Tenant observed at enqueue time. The provider wiring uses the same
  /// `TenantStore.shared` instance as the interceptor and the drain; a test can
  /// inject a reader to prove the value is captured when the row is minted,
  /// not looked up later under a different selection.
  final Future<int?> Function() _tenantReader;

  /// Account observed at enqueue time. A queue survives sign-out, so the
  /// drain needs this to prove the row still belongs to the signed-in user.
  final Future<int?> Function() _accountReader;

  @override
  Future<CalculatorCatalog> getCatalog() async {
    final dto = await _remote.getCatalog();
    return dto.toDomain();
  }

  @override
  Future<CalculatorConfig> getConfig(String domain, String slug) =>
      _remote.getConfig(domain, slug);

  /// Calculates, then records the result to `PUT /api/v1/calculation-snapshots`.
  ///
  /// The controller's comment used to claim this persistence was "handled in
  /// repo". It was not: nothing was ever written, so a user's calculation
  /// history was in-memory only and vanished on every cold start, and the
  /// server's snapshot collection stayed empty.
  ///
  /// Recorded **after** the result is in hand and never allowed to delay it.
  /// A snapshot that fails to record costs history, not correctness, so the
  /// error is swallowed deliberately - but it is logged, because a silent
  /// failure here looks exactly like "the feature was never implemented".
  @override
  Future<CalculationResult> calculate({
    required String domain,
    required String slug,
    required Map<String, dynamic> inputs,
    required String idempotencyKey,
  }) async {
    final result = await _remote.calculate(
      domain: domain,
      slug: slug,
      inputs: inputs,
      idempotencyKey: idempotencyKey,
    );
    await _recordSnapshot(
      domain: domain,
      slug: slug,
      inputs: inputs,
      result: result,
    );
    return result;
  }

  Future<void> _recordSnapshot({
    required String domain,
    required String slug,
    required Map<String, dynamic> inputs,
    required CalculationResult result,
  }) async {
    final queue = _queue;
    if (queue == null) return;
    try {
      // Capture the tenant and account *now*, while the result belongs to
      // this session. The queue survives sign-out, so an unbound snapshot
      // could otherwise be replayed by the next user on the device.
      final tenantId = await _tenantReader();
      final accountId = await _accountReader();
      await queue.enqueueSnapshot(
        domain: domain,
        calculatorSlug: slug,
        inputs: inputs,
        // `CalculationResult.data` is already a Map<String, dynamic>, which is
        // exactly what the server requires of result_payload.
        result: result.data,
        tenantId: tenantId,
        accountId: accountId,
      );
    } on Object catch (error) {
      AppLogger.w('calculation snapshot not queued', error);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> getHistory(String domain, String slug) =>
      _remote.getHistory(domain, slug);

  @override
  Future<CalculatorPermalink> createPermalink({
    required String domain,
    required String calculatorSlug,
    required Map<String, dynamic> inputs,
    required Map<String, dynamic> results,
  }) async {
    final dto = await _remote.createPermalink(
      domain: domain,
      calculatorSlug: calculatorSlug,
      inputs: inputs,
      results: results,
    );
    return dto.toDomain();
  }

  @override
  Future<CalculatorAssistant> assist({
    required String message,
    String? domain,
    String? slug,
    String? name,
    List<Map<String, dynamic>>? fields,
    Map<String, dynamic>? currentInputs,
  }) async {
    final dto = await _remote.assist(
      message: message,
      domain: domain,
      slug: slug,
      name: name,
      fields: fields,
      currentInputs: currentInputs,
    );
    return dto.toDomain();
  }
}
