import 'package:cantae/domain/core/result.dart';
import 'package:cantae/domain/package/package_ports.dart';
import 'package:share_plus/share_plus.dart';

/// [FileSharer] backed by `share_plus` (AD-022): the system share sheet.
class SharePlusFileSharer implements FileSharer {
  const SharePlusFileSharer({
    Future<ShareResult> Function(ShareParams params) share = _shareWithPlugin,
  }) : _share = share;

  final Future<ShareResult> Function(ShareParams params) _share;

  static Future<ShareResult> _shareWithPlugin(ShareParams params) =>
      SharePlus.instance.share(params);

  @override
  Future<Result<ShareOutcome, PackageFailure>> share(
    String path, {
    required String mimeType,
  }) async {
    try {
      final result = await _share(
        ShareParams(files: [XFile(path, mimeType: mimeType)]),
      );
      // Android often cannot tell, so `unavailable` counts as done (PKG-08).
      return Result.success(
        result.status == ShareResultStatus.dismissed
            ? ShareOutcome.dismissed
            : ShareOutcome.shared,
      );
    } catch (_) {
      return Result.failure(PackageFailure(code: 'package.share-failed'));
    }
  }
}
