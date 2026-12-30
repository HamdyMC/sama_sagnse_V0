import 'dart:io';

Future<File> _resolveFile(String fileName) async {
  // Sur Android, `Directory.systemTemp.parent` pointe vers `/data/user/0/<pkg>`,
  // où le sous-dossier `files` est privé, persistant et sans permission requise.
  try {
    final appFilesDir = Directory('${Directory.systemTemp.parent.path}/files');
    if (!await appFilesDir.exists()) {
      await appFilesDir.create(recursive: true);
    }
    return File('${appFilesDir.path}/$fileName');
  } catch (_) {
    return File('${Directory.systemTemp.path}/$fileName');
  }
}

Future<String?> readPersistedJson(String fileName) async {
  try {
    final file = await _resolveFile(fileName);
    if (await file.exists()) {
      return await file.readAsString();
    }
  } catch (_) {}
  return null;
}

Future<void> writePersistedJson(String fileName, String contents) async {
  try {
    final file = await _resolveFile(fileName);
    await file.writeAsString(contents, flush: true);
  } catch (_) {}
}

Future<void> clearPersistedJson(String fileName) async {
  try {
    final file = await _resolveFile(fileName);
    if (await file.exists()) {
      await file.delete();
    }
  } catch (_) {}
}
