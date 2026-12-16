import 'package:file_picker/file_picker.dart';

/// A file chosen with file_picker.
class PickedFile {
  final String name;

  /// Local path (sent as multipart to the PHP API; demo mode stores it).
  final String path;
  const PickedFile(this.name, this.path);
}

/// Thin wrappers around file_picker (PDFs). Photos use image_picker (utils/photo_pick.dart).
class FilePick {
  FilePick._();

  /// Lets the user choose a PDF. Returns null if cancelled.
  static Future<PickedFile?> pdf() async {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['pdf']);
    if (f == null) return null;
    return PickedFile(f.name, f.path ?? f.name);
  }

  /// Lets the user choose a photo or a PDF (report attachments).
  static Future<PickedFile?> imageOrPdf() async {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp']);
    if (f == null) return null;
    return PickedFile(f.name, f.path ?? f.name);
  }

  /// Lets the user choose an image file. Returns the local path (or the name when no path exists).
  static Future<String?> imagePath() async {
    final f = await FilePicker.pickFile(type: FileType.image);
    if (f == null) return null;
    return f.path ?? f.name;
  }
}
