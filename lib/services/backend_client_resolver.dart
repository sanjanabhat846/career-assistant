import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import '../repositories/auth_repository.dart';
import 'backend_analyzer_service.dart';

/// Resolves [BackendAnalyzerService] for screens/views:
/// 1. Uses explicit [override] when injected (e.g., tests).
/// 2. Otherwise looks up an inherited [BackendAnalyzerService] provider.
/// 3. Otherwise builds one wired to [AuthProvider] (when present) so
///    `Authorization: Bearer <token>` and `X-User-Id` headers are sent.
BackendAnalyzerService resolveBackendAnalyzerService(
  BuildContext context,
  BackendAnalyzerService? override,
) {
  if (override != null) return override;

  try {
    final provided = Provider.of<BackendAnalyzerService?>(
      context,
      listen: false,
    );
    if (provided != null) return provided;
  } on ProviderNotFoundException {
    // Fall back when a widget is mounted standalone without MultiProvider.
  }

  AuthProvider? auth;
  try {
    auth = Provider.of<AuthProvider?>(context, listen: false);
  } on ProviderNotFoundException {
    auth = null;
  }

  return BackendAnalyzerService(
    idTokenProvider: auth?.getIdToken,
    userIdProvider: () => auth?.authUser?.uid,
  );
}
