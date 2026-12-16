import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../widgets/common.dart';
import 'ui.dart';

enum PhotoAction { camera, gallery, view, remove }

/// Camera / gallery picker (image_picker). Images are resized on the phone
/// so uploads stay well under the 5 MB server limit.
class PhotoPick {
  PhotoPick._();
  static final _picker = ImagePicker();

  /// Returns the local file path, or null when cancelled.
  static Future<String?> pick(ImageSource source, {double maxWidth = 1600}) async {
    final x = await _picker.pickImage(source: source, maxWidth: maxWidth, maxHeight: maxWidth, imageQuality: 85);
    return x?.path;
  }

  /// Bottom sheet: Take photo · Choose from gallery · (View) · (Remove).
  static Future<PhotoAction?> chooseAction(
    BuildContext context, {
    required String title,
    String? subtitle,
    bool canView = false,
    bool canRemove = false,
    String removeLabel = 'Remove photo',
  }) {
    return showAppSheet<PhotoAction>(
      context,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        Widget tile(PhotoAction a, IconData icon, String label, {bool danger = false}) => ListTile(
              leading: Icon(icon, color: danger ? cs.error : cs.primary),
              title: Text(label, style: danger ? TextStyle(color: cs.error, fontWeight: FontWeight.w600) : null),
              onTap: () => Navigator.pop(ctx, a),
            );
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            SheetHeader(title: title, subtitle: subtitle, icon: Icons.photo_camera_rounded),
            tile(PhotoAction.camera, Icons.photo_camera_outlined, 'Take a photo'),
            tile(PhotoAction.gallery, Icons.photo_library_outlined, 'Choose from gallery'),
            if (canView) tile(PhotoAction.view, Icons.fullscreen_rounded, 'View photo'),
            if (canRemove) tile(PhotoAction.remove, Icons.delete_outline_rounded, removeLabel, danger: true),
          ],
        );
      },
    );
  }

  /// Full flow: choose action → pick → upload (with snackbar), or confirm + remove.
  /// Returns true when something changed.
  static Future<bool> pickAndUpload(
    BuildContext context, {
    required String title,
    String? subtitle,
    String? current,
    required Future<String> Function(String path) upload,
    Future<String> Function()? remove,
    void Function(String src)? onView,
    String removeLabel = 'Remove photo',
    double maxWidth = 1600,
  }) async {
    final action = await chooseAction(
      context,
      title: title,
      subtitle: subtitle,
      canView: current != null && onView != null,
      canRemove: current != null && remove != null,
      removeLabel: removeLabel,
    );
    if (action == null || !context.mounted) return false;
    switch (action) {
      case PhotoAction.view:
        onView?.call(current!);
        return false;
      case PhotoAction.remove:
        final ok = await confirm(context, removeLabel, 'Are you sure? This cannot be undone.',
            destructive: true, confirmLabel: 'Remove', icon: Icons.delete_outline_rounded);
        if (!ok || !context.mounted) return false;
        return runAction(context, remove!);
      case PhotoAction.camera:
      case PhotoAction.gallery:
        String? path;
        try {
          path = await pick(action == PhotoAction.camera ? ImageSource.camera : ImageSource.gallery, maxWidth: maxWidth);
        } catch (e) {
          if (context.mounted) showMsg(context, 'Could not open the ${action == PhotoAction.camera ? 'camera' : 'gallery'}: $e', error: true);
          return false;
        }
        if (path == null || !context.mounted) return false;
        return runAction(context, () => upload(path!));
    }
  }
}
