import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../domain/download_item.dart';

class StorageService {
  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDatabase();
    return _db!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'youtube_downloader.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE youtube_downloads (
            id TEXT PRIMARY KEY,
            url TEXT NOT NULL,
            title TEXT NOT NULL,
            reciter TEXT NOT NULL,
            durationSeconds INTEGER NOT NULL,
            thumbnailUrl TEXT NOT NULL,
            progress REAL NOT NULL,
            status TEXT NOT NULL,
            filePath TEXT,
            error TEXT,
            downloadDate TEXT NOT NULL
          )
        ''');
      },
    );
  }

  Future<String> getYoutubeDownloadDirectory() async {
    if (Platform.isAndroid) {
      try {
        final dirs = await getExternalStorageDirectories();
        if (dirs != null && dirs.isNotEmpty) {
          for (final dir in dirs) {
            try {
              final dataPath = dir.path;
              final mediaPath = dataPath
                  .replaceAll('Android/data', 'Android/media')
                  .replaceAll('files', '');
              final path = p.join(mediaPath, 'Quran', 'YouTube');
              final directory = Directory(path);
              
              // Ensure directory exists
              if (!await directory.exists()) {
                await directory.create(recursive: true);
              }
              
              // Test if writeable by writing and deleting a small file
              final testFile = File(p.join(path, '.write_test'));
              await testFile.writeAsString('test');
              await testFile.delete();
              
              debugPrint('Selected writeable media directory: $path');
              return path;
            } catch (e) {
              debugPrint('Failed to use external directory ${dir.path}: $e');
            }
          }
        }
      } catch (e) {
        debugPrint("Error getting external media dirs: $e");
      }
      
      // Fallback 1: Phone memory media directory
      try {
        final path = '/storage/emulated/0/Android/media/com.example.quran_plater/Quran/YouTube';
        final dir = Directory(path);
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        return path;
      } catch (e) {
        debugPrint("Failed to use default Android/media path: $e");
      }

      // Fallback 2: Internal app sandboxed documents directory (always works)
      final docDir = await getApplicationDocumentsDirectory();
      final path = p.join(docDir.path, 'Quran', 'YouTube');
      final dir = Directory(path);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return path;
    } else {
      final docDir = await getApplicationDocumentsDirectory();
      final path = p.join(docDir.path, 'Quran', 'YouTube');
      final dir = Directory(path);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return path;
    }
  }

  Future<void> saveDownload(DownloadItem item) async {
    final db = await database;
    await db.insert(
      'youtube_downloads',
      item.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateDownloadStatus(
    String id,
    DownloadStatus status, {
    double? progress,
    String? filePath,
    String? error,
  }) async {
    final db = await database;
    final Map<String, dynamic> values = {
      'status': status.name,
    };
    if (progress != null) values['progress'] = progress;
    if (filePath != null) values['filePath'] = filePath;
    if (error != null) values['error'] = error;

    await db.update(
      'youtube_downloads',
      values,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<DownloadItem>> getQueue() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'youtube_downloads',
      where: 'status IN (?, ?, ?)',
      whereArgs: [
        DownloadStatus.pending.name,
        DownloadStatus.downloading.name,
        DownloadStatus.paused.name,
      ],
      orderBy: 'downloadDate ASC',
    );
    return maps.map((map) => DownloadItem.fromJson(map)).toList();
  }

  Future<List<DownloadItem>> getHistory() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'youtube_downloads',
      where: 'status IN (?, ?, ?)',
      whereArgs: [
        DownloadStatus.completed.name,
        DownloadStatus.failed.name,
        DownloadStatus.cancelled.name,
      ],
      orderBy: 'downloadDate DESC',
    );
    return maps.map((map) => DownloadItem.fromJson(map)).toList();
  }

  Future<void> deleteDownload(String id) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'youtube_downloads',
      columns: ['filePath'],
      where: 'id = ?',
      whereArgs: [id],
    );
    if (maps.isNotEmpty) {
      final filePath = maps.first['filePath'] as String?;
      if (filePath != null && filePath.isNotEmpty) {
        final file = File(filePath);
        if (await file.exists()) {
          try {
            await file.delete();
          } catch (e) {
            debugPrint("Failed to delete file: $e");
          }
        }
      }
    }
    await db.delete(
      'youtube_downloads',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> clearHistory() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'youtube_downloads',
      columns: ['filePath'],
      where: 'status IN (?, ?, ?)',
      whereArgs: [
        DownloadStatus.completed.name,
        DownloadStatus.failed.name,
        DownloadStatus.cancelled.name,
      ],
    );
    for (final map in maps) {
      final filePath = map['filePath'] as String?;
      if (filePath != null && filePath.isNotEmpty) {
        final file = File(filePath);
        if (await file.exists()) {
          try {
            await file.delete();
          } catch (e) {
            debugPrint("Failed to delete file: $e");
          }
        }
      }
    }
    await db.delete(
      'youtube_downloads',
      where: 'status IN (?, ?, ?)',
      whereArgs: [
        DownloadStatus.completed.name,
        DownloadStatus.failed.name,
        DownloadStatus.cancelled.name,
      ],
    );
  }
}
