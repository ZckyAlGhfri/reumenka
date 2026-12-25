import 'dart:io';
import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  PermissionService._internal();
  static final PermissionService instance = PermissionService._internal();

  /// Memeriksa apakah izin media audio sudah diberikan
  Future<bool> hasAudioPermission() async {
    if (!Platform.isAndroid) return false;

    // Di Android modern, audio diperiksa melalui Permission.audio
    // permission_handler otomatis menyesuaikan antara READ_MEDIA_AUDIO (Android 13+)
    // dan READ_EXTERNAL_STORAGE (Android 12-)
    final status = await Permission.audio.status;
    return status.isGranted;
  }

  /// Meminta izin audio ke pengguna
  Future<PermissionStatus> requestAudioPermission() async {
    final status = await Permission.audio.request();
    return status;
  }

  /// Memeriksa dan meminta izin notifikasi (untuk Now Playing controls di lockscreen)
  Future<bool> requestNotificationPermission() async {
    final status = await Permission.notification.status;
    if (!status.isGranted) {
      final result = await Permission.notification.request();
      return result.isGranted;
    }
    return true;
  }

  /// Membuka halaman Setelan Aplikasi jika user memilih "Don't ask again"
  Future<bool> openAppSettingsPage() async {
    return await openAppSettings();
  }

  /// Memeriksa apakah izin kelola semua file sudah aktif
  Future<bool> hasManageStoragePermission() async {
    if (!Platform.isAndroid) return false;
    return await Permission.manageExternalStorage.isGranted;
  }

  /// Meminta izin kelola semua file (membuka setelan khusus Android/Xiaomi)
  Future<bool> requestManageStoragePermission() async {
    if (!Platform.isAndroid) return false;
    final status = await Permission.manageExternalStorage.request();
    return status.isGranted;
  }
}