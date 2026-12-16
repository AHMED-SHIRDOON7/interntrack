import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import 'ui.dart';

/// Opens an uploaded file (CV, report attachment) in the phone's viewer / browser.
/// In demo mode files are only local paths, so a message is shown instead.
Future<void> openFileUrl(BuildContext context, String? url, {String what = 'file'}) async {
  if (url == null || url.isEmpty) {
    showMsg(context, 'No $what has been uploaded.', error: true);
    return;
  }
  if (!url.startsWith('http')) {
    showMsg(context, AppConfig.useMockData ? 'Demo mode: the $what is not stored on a server.' : 'This $what cannot be opened.',
        error: true);
    return;
  }
  try {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) showMsg(context, 'No app found to open this $what.', error: true);
  } catch (e) {
    if (context.mounted) showMsg(context, 'Could not open the $what: $e', error: true);
  }
}

/// "uploads/cv/3fa9….pdf" → "3fa9….pdf"; nice label for a stored file.
String fileLabel(String? path, {String fallback = 'File'}) {
  if (path == null || path.isEmpty) return fallback;
  final name = path.split(RegExp(r'[\\/]')).last;
  return name.isEmpty ? fallback : name;
}
