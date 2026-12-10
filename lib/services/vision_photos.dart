import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// How a cover that is the person's own photo is written down.
const photoPrefix = 'local:';

/// The person's own cover photos. They stay on this phone: nothing is
/// uploaded, so they cost no storage and show without a connection.
class VisionPhotos {
  const VisionPhotos([this._folder]);

  final Directory? _folder;

  /// Only names this class wrote, so a synced value can never point elsewhere.
  static final _name = RegExp(r'^[\w-]+\.jpg$');

  static Future<VisionPhotos> open() async {
    final documents = await getApplicationDocumentsDirectory();
    return VisionPhotos(Directory('${documents.path}/vision'));
  }

  /// A photo from the gallery, shrunk to at most 800px as it is read. Null
  /// when they change their mind.
  Future<String?> pick() async {
    final folder = _folder;
    if (folder == null) return null;
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 75,
    );
    if (picked == null) return null;
    await folder.create(recursive: true);
    final name = '${const Uuid().v4()}.jpg';
    await picked.saveTo('${folder.path}/$name');
    return '$photoPrefix$name';
  }

  /// The photo behind [ref], if it is on this phone.
  File? file(String? ref) {
    final folder = _folder;
    if (folder == null || ref == null || !ref.startsWith(photoPrefix)) {
      return null;
    }
    final name = ref.substring(photoPrefix.length);
    if (!_name.hasMatch(name)) return null;
    final file = File('${folder.path}/$name');
    return file.existsSync() ? file : null;
  }

  Future<void> delete(String? ref) async {
    await file(ref)?.delete();
  }

  Future<void> clear() async {
    final folder = _folder;
    if (folder != null && folder.existsSync()) {
      await folder.delete(recursive: true);
    }
  }
}

final visionPhotosProvider = Provider<VisionPhotos>(
  (ref) => const VisionPhotos(),
);
