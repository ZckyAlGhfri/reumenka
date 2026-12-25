class SongModel {
  final int? id; // Local SQLite auto-increment ID (Primary Key)
  final int mediaStoreId; // ID unik dari MediaStore Android
  final String title;
  final String artist;
  final String album;
  final String? albumArtist;
  final String? genre;
  final int? year;
  final int? trackNumber;
  final int durationMs;
  final int fileSize;
  final String filePath; // Path saat ini di storage
  final String fileName;
  final String folderPath;
  final String? contentUri; // URI MediaStore (content://media/external/audio/...)
  final int dateAdded;
  final int dateModified;
  final String? fingerprint; // Hash/signature opsional untuk pencarian jika file berpindah di luar app
  final bool hasCustomCover; // Penanda apakah sampul berasal dari kustomisasi user

  const SongModel({
    this.id,
    required this.mediaStoreId,
    required this.title,
    required this.artist,
    required this.album,
    this.albumArtist,
    this.genre,
    this.year,
    this.trackNumber,
    required this.durationMs,
    required this.fileSize,
    required this.filePath,
    required this.fileName,
    required this.folderPath,
    this.contentUri,
    required this.dateAdded,
    required this.dateModified,
    this.fingerprint,
    this.hasCustomCover = false,
  });

  // Konversi dari Map (Database SQLite) ke Object Dart
  factory SongModel.fromMap(Map<String, dynamic> map) {
    return SongModel(
      id: map['id'] as int?,
      mediaStoreId: map['media_store_id'] as int,
      title: map['title'] as String,
      artist: map['artist'] as String,
      album: map['album'] as String,
      albumArtist: map['album_artist'] as String?,
      genre: map['genre'] as String?,
      year: map['year'] as int?,
      trackNumber: map['track_number'] as int?,
      durationMs: map['duration_ms'] as int,
      fileSize: map['file_size'] as int,
      filePath: map['file_path'] as String,
      fileName: map['file_name'] as String,
      folderPath: map['folder_path'] as String,
      contentUri: map['content_uri'] as String?,
      dateAdded: map['date_added'] as int,
      dateModified: map['date_modified'] as int,
      fingerprint: map['fingerprint'] as String?,
      hasCustomCover: (map['has_custom_cover'] as int? ?? 0) == 1,
    );
  }

  // Konversi dari Object Dart ke Map untuk disimpan ke SQLite
  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'media_store_id': mediaStoreId,
      'title': title,
      'artist': artist,
      'album': album,
      'album_artist': albumArtist,
      'genre': genre,
      'year': year,
      'track_number': trackNumber,
      'duration_ms': durationMs,
      'file_size': fileSize,
      'file_path': filePath,
      'file_name': fileName,
      'folder_path': folderPath,
      'content_uri': contentUri,
      'date_added': dateAdded,
      'date_modified': dateModified,
      'fingerprint': fingerprint,
      'has_custom_cover': hasCustomCover ? 1 : 0,
    };
  }

  // Helper untuk membuat salinan baru jika terjadi pembaruan path fisik (Rename/Move)
  SongModel copyWithPhysicalPath({
    required String newFilePath,
    required String newFileName,
    required String newFolderPath,
    int? newDateModified,
  }) {
    return SongModel(
      id: id,
      mediaStoreId: mediaStoreId,
      title: title,
      artist: artist,
      album: album,
      albumArtist: albumArtist,
      genre: genre,
      year: year,
      trackNumber: trackNumber,
      durationMs: durationMs,
      fileSize: fileSize,
      filePath: newFilePath,
      fileName: newFileName,
      folderPath: newFolderPath,
      contentUri: contentUri,
      dateAdded: dateAdded,
      dateModified: newDateModified ?? dateModified,
      fingerprint: fingerprint,
      hasCustomCover: hasCustomCover,
    );
  }
}