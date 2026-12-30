String? _memoryJson;

Future<String?> readPersistedJson(String fileName) async => _memoryJson;

Future<void> writePersistedJson(String fileName, String contents) async {
  _memoryJson = contents;
}

Future<void> clearPersistedJson(String fileName) async {
  _memoryJson = null;
}
