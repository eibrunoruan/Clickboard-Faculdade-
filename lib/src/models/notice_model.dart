class Notice {
  final String name;
  final DateTime? timeCreated;
  final String downloadUrl;
  final String? storagePath;

  Notice({
    required this.name,
    required this.downloadUrl,
    this.timeCreated,
    this.storagePath,
  });
}
