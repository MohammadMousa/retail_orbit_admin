import 'package:flutter/foundation.dart';
import '../services/api_client.dart';

/// The business name and whether first-run setup is still needed, from
/// GET /api/public/deployment.
class DeploymentState extends ChangeNotifier {
  /// Readable from route builders that have no BuildContext.
  static DeploymentState current = DeploymentState();

  bool _setupRequired = false;
  String? _companyName;

  /// Nobody can sign in yet: show first-run setup.
  bool get setupRequired => _setupRequired;
  String? get companyName => _companyName;

  Future<void> load() async {
    try {
      final d = await ApiClient().getDeployment();
      _setupRequired = d['setupRequired'] == true;
      final n = d['companyName']?.toString();
      _companyName = (n == null || n.isEmpty) ? null : n;
    } catch (_) {
      _setupRequired = false;
      _companyName = null;
    }
    notifyListeners();
  }
}
