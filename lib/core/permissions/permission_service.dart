import 'dart:io';
import 'package:days_together/core/ui/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:days_together/shared/widgets/glass_permission_dialog.dart';

class PermissionService {
  static final PermissionService _instance = PermissionService._internal();
  factory PermissionService() => _instance;
  PermissionService._internal();

  Future<bool> requestCameraPermission(BuildContext context) async {
    return _handlePermissionRequest(
      context,
      Permission.camera,
      'Camera Permission Required',
      'We need camera access to capture love notes and drawings to share with your partner.',
      Icons.camera_alt_rounded,
    );
  }

  /// Gates a gallery pick (`ImagePicker.pickImage(source: gallery)`).
  ///
  /// On Android no runtime permission is needed at all: image_picker goes
  /// through the system Photo Picker (or ACTION_GET_CONTENT on older
  /// versions), which grants the app a one-off URI for just the chosen image.
  /// Requesting a permission here used to break every gallery pick on Android
  /// 13+: the SDK level was parsed out of `Platform.operatingSystemVersion`,
  /// which on Android is the kernel string and never contains `API <n>`, so
  /// it always read 0 and fell back to `Permission.storage` -- silently denied
  /// to apps targeting API 33+, with no dialog and no error.
  Future<bool> requestPhotosPermission(BuildContext context) async {
    if (Platform.isAndroid) return true;

    return _handlePermissionRequest(
      context,
      Permission.photos,
      'Storage Access Required',
      'We need access to your photos to choose memory cards and backgrounds.',
      Icons.photo_library_rounded,
    );
  }

  Future<bool> requestNotificationPermission(BuildContext context) async {
    return _handlePermissionRequest(
      context,
      Permission.notification,
      'Notifications Required',
      'We need notification permissions to keep you in sync with your partner\'s mood and notes.',
      Icons.notifications_active_rounded,
    );
  }

  Future<bool> _handlePermissionRequest(
    BuildContext context,
    Permission permission,
    String title,
    String rationale,
    IconData icon,
  ) async {
    final status = await permission.status;

    if (status.isGranted) {
      return true;
    }

    if (status.isPermanentlyDenied) {
      if (!context.mounted) return false;
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => GlassPermissionDialog(
          title: title,
          rationale: rationale,
          icon: icon,
        ),
      );
      return false;
    }

    final result = await permission.request();
    if (result.isGranted) {
      return true;
    }

    if (result.isPermanentlyDenied) {
      if (!context.mounted) return false;
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => GlassPermissionDialog(
          title: title,
          rationale: rationale,
          icon: icon,
        ),
      );
    }

    return false;
  }
}
