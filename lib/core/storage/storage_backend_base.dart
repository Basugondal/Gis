abstract interface class StorageBackend {
  Future<String?> read();
  Future<void> write(String contents);
}
