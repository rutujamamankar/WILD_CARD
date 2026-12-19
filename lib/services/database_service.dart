import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
class DatabaseService {
  static Database? _db;
  static const double reidMatchThreshold = 0.70;

  static final ValueNotifier<int> tigersRevision = ValueNotifier<int>(0);
  static final ValueNotifier<int> sightingsRevision = ValueNotifier<int>(0);

  static const String _bundledDatabaseAsset = 'assets/db/wildcard.db';
  static const String _productionDbName = 'wildcard.db';

  static const Map<String, String> tigerIdToPhotoAsset = {
    'T-01': 'assets/tiger_db_photo/T-54_Matkasur_LEFT.jpg',
    'T-02': 'assets/tiger_db_photo/T-12_Maya_LEFT.jpg',
    'T-03': 'assets/tiger_db_photo/T-114_Choti Madhu_LEFT.jpg',
    'T-04': 'assets/tiger_db_photo/T-07_Bajrang_LEFT.jpg',
    'T-05': 'assets/tiger_db_photo/T-15_Wagdoh_RIGHT.jpg',
    'T-06': 'assets/tiger_db_photo/T-45_Gabbar_LEFT.jpg',
    'T-07': 'assets/tiger_db_photo/T-08_Shivaji_LEFT.jpg',
    'T-08': 'assets/tiger_db_photo/T-64_Rudra_LEFT.jpg',
    'T-09': 'assets/tiger_db_photo/T-23_Choti Tara_LEFT.jpg',
    'T-10': 'assets/tiger_db_photo/T-99_Taru_LEFT.jpg',
    'T-11': 'assets/tiger_db_photo/T-105_Mowgli_LEFT.jpg',
    'T-12': 'assets/tiger_db_photo/T-110_Balram_LEFT.jpg',
    'T-13': 'assets/tiger_db_photo/T-118_Veera_LEFT.jpg',
    'T-14': 'assets/tiger_db_photo/T-125_Sheru_LEFT.jpg',
    'T-15': 'assets/tiger_db_photo/T-16_Roma_LEFT.jpg',
    'T-16': 'assets/tiger_db_photo/T-18_Sonam_LEFT.jpg',
    'T-17': 'assets/tiger_db_photo/T-19_Geeta_LEFT.jpg',
    'T-18': 'assets/tiger_db_photo/T-20_Lara_LEFT.jpg',
    'T-19': 'assets/tiger_db_photo/T-21_Madhuri_LEFT.jpg',
    'T-20': 'assets/tiger_db_photo/T-25_Khali_LEFT.jpg',
    'T-21': 'assets/tiger_db_photo/T-28_Scarface_LEFT.jpg',
    'T-22': 'assets/tiger_db_photo/T-31_Namdeo_LEFT.jpg',
    'T-23': 'assets/tiger_db_photo/T-35_Xylo_LEFT.jpg',
    'T-24': 'assets/tiger_db_photo/T-39_Sharmili_LEFT.jpg',
    'T-25': 'assets/tiger_db_photo/T-42_Katezari Male_LEFT.jpg',
    'T-26': 'assets/tiger_db_photo/T-49_Lightning_LEFT.jpg',
    'T-27': 'assets/tiger_db_photo/T-52_Surya_LEFT.jpg',
    'T-28': 'assets/tiger_db_photo/T-56_Ira_LEFT.jpg',
    'T-29': 'assets/tiger_db_photo/T-60_Jharna_LEFT.jpg',
    'T-30': 'assets/tiger_db_photo/T-65_Shambhu_LEFT.jpg',
    'T-31': 'assets/tiger_db_photo/T-71_Meera_LEFT.jpg',
    'T-32': 'assets/tiger_db_photo/T-75_Bhima_LEFT.jpg',
    'T-33': 'assets/tiger_db_photo/T-80_Urvashi_LEFT.jpg',
    'T-34': 'assets/tiger_db_photo/T-84_Arjun_LEFT.jpg',
    'T-35': 'assets/tiger_db_photo/T-88_Tara_LEFT.jpg',
    'T-36': 'assets/tiger_db_photo/T-92_Nakshatra_LEFT.jpg',
    'T-37': 'assets/tiger_db_photo/T-95_Trishul_LEFT.jpg',
    'T-38': 'assets/tiger_db_photo/T-100_Century_LEFT.jpg',
    'T-39': 'assets/tiger_db_photo/T-104_Sitara_LEFT.jpg',
    'T-40': 'assets/tiger_db_photo/T-108_Karna_LEFT.jpg',
    'T-41': 'assets/tiger_db_photo/T-112_Ananya_LEFT.jpg',
    'T-42': 'assets/tiger_db_photo/T-115_Durgapur Male_LEFT.jpg',
    'T-43': 'assets/tiger_db_photo/T-120_Roarer_LEFT.jpg',
    'T-44': 'assets/tiger_db_photo/T-122_Narmada_LEFT.jpg',
    'T-45': 'assets/tiger_db_photo/T-124_Shaktiman_LEFT.jpg',
    'T-46': 'assets/tiger_db_photo/T-126_Kaveri_LEFT.jpg',
    'T-47': 'assets/tiger_db_photo/T-128_Kolsa Prince_LEFT.jpg',
    'T-48': 'assets/tiger_db_photo/T-130_Godavari_LEFT.jpg',
    'T-49': 'assets/tiger_db_photo/T-135_Brahma_LEFT.jpg',
    'T-50': 'assets/tiger_db_photo/T-03_Yuvraj_LEFT.jpg',
  };

  static const Map<String, String> commonNameToPhotoAsset = {
    'matkasur': 'assets/tiger_db_photo/T-54_Matkasur_LEFT.jpg',
    'maya': 'assets/tiger_db_photo/T-12_Maya_LEFT.jpg',
    'choti madhu': 'assets/tiger_db_photo/T-114_Choti Madhu_LEFT.jpg',
    'bajrang': 'assets/tiger_db_photo/T-07_Bajrang_LEFT.jpg',
    'wagdoh': 'assets/tiger_db_photo/T-15_Wagdoh_RIGHT.jpg',
    'gabbar': 'assets/tiger_db_photo/T-45_Gabbar_LEFT.jpg',
    'shivaji': 'assets/tiger_db_photo/T-08_Shivaji_LEFT.jpg',
    'rudra': 'assets/tiger_db_photo/T-64_Rudra_LEFT.jpg',
    'choti tara': 'assets/tiger_db_photo/T-23_Choti Tara_LEFT.jpg',
    'taru': 'assets/tiger_db_photo/T-99_Taru_LEFT.jpg',
    'mowgli': 'assets/tiger_db_photo/T-105_Mowgli_LEFT.jpg',
    'balram': 'assets/tiger_db_photo/T-110_Balram_LEFT.jpg',
    'veera': 'assets/tiger_db_photo/T-118_Veera_LEFT.jpg',
    'sheru': 'assets/tiger_db_photo/T-125_Sheru_LEFT.jpg',
    'roma': 'assets/tiger_db_photo/T-16_Roma_LEFT.jpg',
    'sonam': 'assets/tiger_db_photo/T-18_Sonam_LEFT.jpg',
    'geeta': 'assets/tiger_db_photo/T-19_Geeta_LEFT.jpg',
    'lara': 'assets/tiger_db_photo/T-20_Lara_LEFT.jpg',
    'madhuri': 'assets/tiger_db_photo/T-21_Madhuri_LEFT.jpg',
    'khali': 'assets/tiger_db_photo/T-25_Khali_LEFT.jpg',
    'scarface': 'assets/tiger_db_photo/T-28_Scarface_LEFT.jpg',
    'namdeo': 'assets/tiger_db_photo/T-31_Namdeo_LEFT.jpg',
    'xylo': 'assets/tiger_db_photo/T-35_Xylo_LEFT.jpg',
    'sharmili': 'assets/tiger_db_photo/T-39_Sharmili_LEFT.jpg',
    'katezari male': 'assets/tiger_db_photo/T-42_Katezari Male_LEFT.jpg',
    'lightning': 'assets/tiger_db_photo/T-49_Lightning_LEFT.jpg',
    'surya': 'assets/tiger_db_photo/T-52_Surya_LEFT.jpg',
    'ira': 'assets/tiger_db_photo/T-56_Ira_LEFT.jpg',
    'jharna': 'assets/tiger_db_photo/T-60_Jharna_LEFT.jpg',
    'shambhu': 'assets/tiger_db_photo/T-65_Shambhu_LEFT.jpg',
    'meera': 'assets/tiger_db_photo/T-71_Meera_LEFT.jpg',
    'bhima': 'assets/tiger_db_photo/T-75_Bhima_LEFT.jpg',
    'urvashi': 'assets/tiger_db_photo/T-80_Urvashi_LEFT.jpg',
    'arjun': 'assets/tiger_db_photo/T-84_Arjun_LEFT.jpg',
    'tara': 'assets/tiger_db_photo/T-88_Tara_LEFT.jpg',
    'nakshatra': 'assets/tiger_db_photo/T-92_Nakshatra_LEFT.jpg',
    'trishul': 'assets/tiger_db_photo/T-95_Trishul_LEFT.jpg',
    'century': 'assets/tiger_db_photo/T-100_Century_LEFT.jpg',
    'sitara': 'assets/tiger_db_photo/T-104_Sitara_LEFT.jpg',
    'karna': 'assets/tiger_db_photo/T-108_Karna_LEFT.jpg',
    'ananya': 'assets/tiger_db_photo/T-112_Ananya_LEFT.jpg',
    'durgapur male': 'assets/tiger_db_photo/T-115_Durgapur Male_LEFT.jpg',
    'roarer': 'assets/tiger_db_photo/T-120_Roarer_LEFT.jpg',
    'narmada': 'assets/tiger_db_photo/T-122_Narmada_LEFT.jpg',
    'shaktiman': 'assets/tiger_db_photo/T-124_Shaktiman_LEFT.jpg',
    'kaveri': 'assets/tiger_db_photo/T-126_Kaveri_LEFT.jpg',
    'kolsa prince': 'assets/tiger_db_photo/T-128_Kolsa Prince_LEFT.jpg',
    'godavari': 'assets/tiger_db_photo/T-130_Godavari_LEFT.jpg',
    'brahma': 'assets/tiger_db_photo/T-135_Brahma_LEFT.jpg',
    'yuvraj': 'assets/tiger_db_photo/T-03_Yuvraj_LEFT.jpg',
  };

  /// Resolves any database image path, tiger ID, or common name into a valid
  /// Flutter asset path pointing to assets/tiger_db_photo/...
  static String? resolveTigerPhotoAsset({
    String? tigerId,
    String? commonName,
    String? dbPath,
    String? flankSide,
  }) {
    final cleanDbPath = dbPath?.trim();

    // 1. If dbPath is already a valid assets/tiger_db_photo path, use it directly
    if (cleanDbPath != null &&
        cleanDbPath.startsWith('assets/tiger_db_photo/') &&
        !cleanDbPath.contains('tiger.jpeg')) {
      return cleanDbPath;
    }

    // 1b. If dbPath starts with tiger_db_photo/, prepend assets/
    if (cleanDbPath != null &&
        cleanDbPath.startsWith('tiger_db_photo/') &&
        !cleanDbPath.contains('tiger.jpeg')) {
      return 'assets/$cleanDbPath';
    }

    // 2. If dbPath starts with data/catalog/ or catalog/, transform to assets/tiger_db_photo/
    if (cleanDbPath != null &&
        (cleanDbPath.startsWith('data/catalog/') ||
            cleanDbPath.startsWith('catalog/'))) {
      final idMatch = RegExp(r'(T-\d+)', caseSensitive: false).firstMatch(cleanDbPath);
      if (idMatch != null) {
        final extractedId = idMatch.group(1)!.toUpperCase();
        if (tigerIdToPhotoAsset.containsKey(extractedId)) {
          return tigerIdToPhotoAsset[extractedId];
        }
      }
      return cleanDbPath.startsWith('data/catalog/')
          ? cleanDbPath.replaceFirst('data/catalog/', 'assets/tiger_db_photo/')
          : cleanDbPath.replaceFirst('catalog/', 'assets/tiger_db_photo/');
    }

    // 3. Resolve by tiger_id (e.g. T-01 to T-50)
    if (tigerId != null && tigerId.trim().isNotEmpty) {
      final cleanId = tigerId.trim().toUpperCase();
      if (tigerIdToPhotoAsset.containsKey(cleanId)) {
        return tigerIdToPhotoAsset[cleanId];
      }
    }

    // 4. Resolve by common_name (e.g. Maya, Wagdoh)
    if (commonName != null && commonName.trim().isNotEmpty) {
      final cleanName = commonName.trim().toLowerCase();
      if (commonNameToPhotoAsset.containsKey(cleanName)) {
        return commonNameToPhotoAsset[cleanName];
      }
    }

    // 5. If dbPath is a device file or custom non-placeholder asset path, return it
    if (cleanDbPath != null &&
        cleanDbPath.isNotEmpty &&
        cleanDbPath != 'assets/images/tiger.jpeg') {
      if (cleanDbPath.startsWith('/') ||
          cleanDbPath.startsWith('file:') ||
          cleanDbPath.contains(':\\') ||
          File(cleanDbPath).existsSync()) {
        return cleanDbPath;
      }
      if (cleanDbPath.startsWith('assets/')) {
        return cleanDbPath;
      }
      return 'assets/$cleanDbPath';
    }

    return null;
  }

  static Future<Database>? _initDbFuture;

  static Future<Database> get database async {
    final currentDb = _db;
    if (currentDb != null && currentDb.isOpen) {
      return currentDb;
    }

    // Reset future if currentDb is closed
    _initDbFuture = null;
    _initDbFuture = _initDatabase();
    try {
      final db = await _initDbFuture!;
      _db = db;
      return db;
    } catch (e) {
      _initDbFuture = null;
      _db = null;
      rethrow;
    }
  }

  static Future<Database> _initDatabase() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final writablePath = join(docsDir.path, _productionDbName);
    final bytes = await rootBundle.load(_bundledDatabaseAsset);
    final dbFile = File(writablePath);

    final expectedLength = bytes.lengthInBytes;
    final fileExists = await dbFile.exists();
    final fileLength = fileExists ? await dbFile.length() : 0;
    final markerFile = File(join(docsDir.path, 'wildcard_catalog_v6.ready'));
    final markerExists = await markerFile.exists();

    // Only install/update baseline from asset if file does not exist,
    // marker is absent, or file is smaller than the baseline asset.
    if (!fileExists || !markerExists || fileLength < expectedLength) {
      debugPrint(
        '[DatabaseService] Installing baseline bundled database '
        '(fileLength=$fileLength, expectedBytes=$expectedLength).',
      );
      final dbBytes = bytes.buffer.asUint8List(
        bytes.offsetInBytes,
        bytes.lengthInBytes,
      );
      await dbFile.writeAsBytes(dbBytes, flush: true);
      await markerFile.writeAsString('v6', flush: true);
    }

    final db = await openDatabase(
      writablePath,
      version: 1,
      singleInstance: true,
    );

    // Ensure sync_status column exists on tigers table for delta tracking
    try {
      final cols = await db.rawQuery('PRAGMA table_info(tigers)');
      final hasSyncStatus = cols.any((c) => c['name'] == 'sync_status');
      if (!hasSyncStatus) {
        await db.execute("ALTER TABLE tigers ADD COLUMN sync_status VARCHAR(16) DEFAULT 'SYNCED_DESKTOP'");
        debugPrint('[DatabaseService] Added sync_status column to tigers table.');
      }
    } catch (e) {
      debugPrint('[DatabaseService] PRAGMA table_info(tigers) check: $e');
    }

    // Self-healing check: Ensure all 50 catalog tigers have valid photo paths in exemplar_gallery
    try {
      final batch = db.batch();
      for (final entry in tigerIdToPhotoAsset.entries) {
        final tid = entry.key;
        final photoPath = entry.value;
        final flank = photoPath.contains('RIGHT') ? 'RIGHT' : 'LEFT';
        batch.rawUpdate('''
          UPDATE exemplar_gallery
          SET image_path = ?, flank_side = ?, is_primary = 1
          WHERE LOWER(TRIM(tiger_id)) = LOWER(TRIM(?)) AND (
            image_path IS NULL OR 
            image_path = '' OR 
            image_path LIKE '%tiger.jpeg' OR 
            image_path LIKE '%WhatsApp%' OR 
            image_path LIKE 'data/catalog/%' OR 
            image_path LIKE 'catalog/%'
          )
        ''', [photoPath, flank, tid]);
        batch.rawInsert('''
          INSERT OR IGNORE INTO exemplar_gallery (tiger_id, image_path, flank_side, modality, sharpness_score, is_primary)
          SELECT ?, ?, ?, 'RGB_DAY', 0.98, 1
          WHERE NOT EXISTS (
            SELECT 1 FROM exemplar_gallery WHERE LOWER(TRIM(tiger_id)) = LOWER(TRIM(?))
          )
        ''', [tid, photoPath, flank, tid]);
      }
      await batch.commit(noResult: true);
    } catch (e) {
      debugPrint('[DatabaseService] Exemplar self-healing check: $e');
    }

    return db;
  }

  // --- Tigers Roster Queries ---
  static Future<List<Map<String, dynamic>>> getRegisteredTigers() async {
    try {
      final db = await database;
      return await db.rawQuery('''
        SELECT t.tiger_id, t.common_name, t.sex, t.status,
               t.first_recorded_date, t.notes,
               COALESCE(bp.profile_count, 0) AS biometric_profile_count,
               bp.embedding_bytes,
               COALESCE(bp.flank_coverage, 'Not recorded') AS flank_coverage,
               (
                 SELECT eg.image_path
                 FROM exemplar_gallery AS eg
                 WHERE LOWER(TRIM(eg.tiger_id)) = LOWER(TRIM(t.tiger_id))
                 ORDER BY eg.is_primary DESC, eg.exemplar_id DESC
                 LIMIT 1
               ) AS primary_image_path,
               (
                 SELECT c.sub_range
                 FROM sightings_log AS s
                 INNER JOIN camera_stations AS c
                   ON c.station_id = s.station_id
                 WHERE s.tiger_id = t.tiger_id
                   AND s.verified_flag = 1
                 ORDER BY s.sighting_timestamp DESC, s.sighting_id DESC
                 LIMIT 1
               ) AS last_verified_location
        FROM tigers AS t
        LEFT JOIN (
          SELECT tiger_id, COUNT(*) AS profile_count,
                 MIN(length(embedding_blob)) AS embedding_bytes,
                 group_concat(DISTINCT flank_side) AS flank_coverage
          FROM biometric_profiles
          GROUP BY tiger_id
        ) AS bp ON bp.tiger_id = t.tiger_id
        ORDER BY t.tiger_id ASC
      ''');
    } catch (e) {
      debugPrint('DatabaseService.getRegisteredTigers error: $e');
      rethrow;
    }
  }

  static Future<Map<String, dynamic>?> getTigerById(String tigerId) async {
    try {
      final db = await database;
      final results = await db.query(
        'tigers',
        where: 'tiger_id = ?',
        whereArgs: [tigerId],
        limit: 1,
      );
      return results.isNotEmpty ? results.first : null;
    } catch (e) {
      debugPrint('DatabaseService.getTigerById error: $e');
      return null;
    }
  }

  static Future<int> getTigerCount() async {
    try {
      final db = await database;
      final result = await db.rawQuery('SELECT COUNT(*) as count FROM tigers');
      if (result.isNotEmpty) {
        return Sqflite.firstIntValue(result) ?? 0;
      }
      return 0;
    } catch (e) {
      debugPrint('DatabaseService.getTigerCount error: $e');
      return 0;
    }
  }

  static String computeNextTigerIdFromExisting(Iterable<String> existingIds) {
    int maxNum = 0;
    final regExp = RegExp(r'\d+');
    for (final idStr in existingIds) {
      final match = regExp.firstMatch(idStr);
      if (match != null) {
        final num = int.tryParse(match.group(0) ?? '') ?? 0;
        if (num > maxNum) {
          maxNum = num;
        }
      }
    }
    final nextNum = maxNum + 1;
    return nextNum < 10 ? 'T-0$nextNum' : 'T-$nextNum';
  }

  static Future<String> getNextTigerId() async {
    try {
      final db = await database;
      final rows = await db.rawQuery('SELECT tiger_id FROM tigers');
      final ids = rows.map((row) => row['tiger_id']?.toString() ?? '');
      return computeNextTigerIdFromExisting(ids);
    } catch (e) {
      debugPrint('DatabaseService.getNextTigerId error: $e');
      return 'T-01';
    }
  }

  // --- Camera Stations Queries ---
  static Future<List<Map<String, dynamic>>> getCameraStations() async {
    try {
      final db = await database;
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name='camera_stations'",
      );
      if (tables.isEmpty) {
        throw StateError('Database table camera_stations is missing.');
      }
      return await db.query('camera_stations', orderBy: 'station_id ASC');
    } catch (e) {
      debugPrint('DatabaseService.getCameraStations error: $e');
      rethrow;
    }
  }

  // --- Sightings Ledger Queries ---
  static Future<int> insertSighting(Map<String, dynamic> sighting) async {
    try {
      final db = await database;
      final sightingId = await db.insert('sightings_log', sighting);
      sightingsRevision.value++;
      debugPrint(
        '[SQLite] Inserted sighting_id=$sightingId, '
        'tiger_id=${sighting['tiger_id']}, '
        'station_id=${sighting['station_id']}, '
        'flank=${sighting['flank_detected']}, '
        'filename=${sighting['image_filename']}.',
      );
      return sightingId;
    } catch (e) {
      debugPrint('DatabaseService.insertSighting error: $e');
      rethrow;
    }
  }

  static Future<List<Map<String, dynamic>>> getAllSightings() async {
    try {
      final db = await database;
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name='sightings_log'",
      );
      if (tables.isEmpty) {
        throw StateError('Database table sightings_log is missing.');
      }
      return await db.rawQuery('''
        SELECT s.*, t.common_name, t.sex, t.status, t.health_status, c.sub_range, c.range_zone
        FROM sightings_log AS s
        LEFT JOIN tigers AS t ON t.tiger_id = s.tiger_id
        LEFT JOIN camera_stations AS c ON c.station_id = s.station_id
        ORDER BY s.sighting_timestamp DESC, s.sighting_id DESC
      ''');
    } catch (e) {
      debugPrint('DatabaseService.getAllSightings error: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getLocalSyncQueue() async {
    try {
      final db = await database;
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name='sightings_log'",
      );
      if (tables.isEmpty) {
        throw StateError('Database table sightings_log is missing.');
      }
      return await db.rawQuery('''
        SELECT s.*, t.common_name, t.sex, t.status, t.health_status, c.sub_range, c.range_zone
        FROM sightings_log AS s
        LEFT JOIN tigers AS t ON t.tiger_id = s.tiger_id
        LEFT JOIN camera_stations AS c ON c.station_id = s.station_id
        WHERE UPPER(TRIM(s.sync_status)) = 'LOCAL' OR UPPER(TRIM(s.sync_status)) = 'PENDING'
        ORDER BY s.sighting_timestamp DESC, s.sighting_id DESC
      ''');
    } catch (e) {
      debugPrint('DatabaseService.getLocalSyncQueue error: $e');
      return [];
    }
  }

  // --- Biometric Profiles & Embeddings Queries ---
  static Float32List decodeFloat32Embedding(Object? blob) {
    late final Uint8List bytes;
    if (blob is Uint8List) {
      bytes = blob;
    } else if (blob is List<int>) {
      bytes = Uint8List.fromList(blob);
    } else {
      throw const FormatException('Embedding blob is not a byte array.');
    }
    if (bytes.lengthInBytes != 512 * 4) {
      throw FormatException(
        'Expected a 512-dimensional float32 embedding (2048 bytes), '
        'received ${bytes.lengthInBytes} bytes.',
      );
    }
    final data = ByteData.sublistView(bytes);
    final embedding = Float32List.fromList(
      List<double>.generate(
        512,
        (index) => data.getFloat32(index * 4, Endian.little),
        growable: false,
      ),
    );
    if (embedding.any((value) => !value.isFinite)) {
      throw const FormatException('Embedding contains a non-finite value.');
    }
    return embedding;
  }

  static Uint8List encodeFloat32Embedding(List<double> embedding) {
    if (embedding.length != 512) {
      throw ArgumentError(
        'Expected a 512-dimensional float32 embedding, received ${embedding.length}.',
      );
    }
    final byteData = ByteData(512 * 4);
    for (var i = 0; i < 512; i++) {
      byteData.setFloat32(i * 4, embedding[i], Endian.little);
    }
    return byteData.buffer.asUint8List();
  }

  static Future<Map<String, dynamic>> findBestTigerMatch(
    List<double> embedding, {
    List<double>? alternateEmbedding,
    required String flankSide,
    required String modality,
  }) async {
    if (embedding.length != 512 || embedding.any((value) => !value.isFinite)) {
      throw ArgumentError(
        'Re-ID matching requires exactly 512 finite embedding values.',
      );
    }
    final normalizedFlank = flankSide.toUpperCase();
    final normalizedModality = modality.toUpperCase();
    if (normalizedFlank != 'LEFT' &&
        normalizedFlank != 'RIGHT' &&
        normalizedFlank != 'OTHER') {
      throw ArgumentError.value(
        flankSide,
        'flankSide',
        'Must be LEFT, RIGHT, or OTHER.',
      );
    }
    if (normalizedModality != 'RGB_DAY' && normalizedModality != 'IR_NIGHT') {
      throw ArgumentError.value(
        modality,
        'modality',
        'Must be RGB_DAY or IR_NIGHT.',
      );
    }

    final inputNorm = math.sqrt(
      embedding.fold<double>(0, (sum, value) => sum + value * value),
    );
    if (inputNorm == 0 || !inputNorm.isFinite) {
      throw ArgumentError('Re-ID embedding must have a non-zero finite norm.');
    }

    final double? altInputNorm = (alternateEmbedding != null &&
            alternateEmbedding.length == 512 &&
            alternateEmbedding.every((v) => v.isFinite))
        ? math.sqrt(
            alternateEmbedding.fold<double>(0, (sum, v) => sum + v * v),
          )
        : null;

    final db = await database;
    final rows = await db.rawQuery('''
      SELECT bp.profile_id, bp.tiger_id, t.common_name AS common_name,
             t.sex AS tiger_sex, t.status AS tiger_status,
             t.is_vaccinated AS is_vaccinated,
             t.health_status AS health_status,
             t.medical_notes AS medical_notes,
             t.notes AS notes,
             bp.flank_side,
             bp.embedding_blob
      FROM biometric_profiles AS bp
      INNER JOIN tigers AS t ON t.tiger_id = bp.tiger_id
    ''');

    debugPrint(
      '[REID-MATCH] Comparing input embedding against ${rows.length} master biometric profiles '
      '(detected_flank=$normalizedFlank, modality=$normalizedModality, threshold=$reidMatchThreshold, '
      'hasAltNorm=${altInputNorm != null}).',
    );

    final scoredCandidates = <Map<String, dynamic>>[];
    Map<String, dynamic>? bestOverall;
    var bestOverallSimilarity = -2.0;

    Map<String, dynamic>? bestFlankMatch;
    var bestFlankSimilarity = -2.0;

    for (final row in rows) {
      final reference = decodeFloat32Embedding(row['embedding_blob']);
      var dotProduct = 0.0;
      var altDotProduct = 0.0;
      var referenceNormSquared = 0.0;
      for (var i = 0; i < embedding.length; i++) {
        dotProduct += embedding[i] * reference[i];
        if (alternateEmbedding != null) {
          altDotProduct += alternateEmbedding[i] * reference[i];
        }
        referenceNormSquared += reference[i] * reference[i];
      }
      if (referenceNormSquared == 0) continue;

      final refNorm = math.sqrt(referenceNormSquared);
      var similarity = (dotProduct / (inputNorm * refNorm))
          .clamp(-1.0, 1.0)
          .toDouble();

      if (altInputNorm != null && altInputNorm > 0) {
        final altSim = (altDotProduct / (altInputNorm * refNorm))
            .clamp(-1.0, 1.0)
            .toDouble();
        if (altSim > similarity) {
          similarity = altSim;
        }
      }

      final rowFlank = (row['flank_side'] as String?)?.toUpperCase() ?? '';
      final rawVax = row['is_vaccinated'];
      final bool isVax = rawVax == 1 || rawVax == true || rawVax == '1';

      final candidate = <String, dynamic>{
        'profile_id': row['profile_id'],
        'candidate_tiger_id': row['tiger_id'],
        'candidate_common_name': row['common_name'],
        'tiger_sex': row['tiger_sex'],
        'tiger_status': row['tiger_status'],
        'is_vaccinated': isVax,
        'health_status': row['health_status'] ?? 'HEALTHY',
        'medical_notes': row['medical_notes'] ?? '',
        'notes': row['notes'] ?? '',
        'profile_flank': row['flank_side'],
        'cosine_similarity': similarity,
      };

      scoredCandidates.add(candidate);

      if (rowFlank == normalizedFlank && similarity > bestFlankSimilarity) {
        bestFlankSimilarity = similarity;
        bestFlankMatch = candidate;
      }

      if (similarity > bestOverallSimilarity) {
        bestOverallSimilarity = similarity;
        bestOverall = candidate;
      }
    }

    if (bestOverall == null) {
      debugPrint('[REID-MATCH] No biometric profiles available in database.');
      return {
        'tiger_id': null,
        'common_name': null,
        'candidate_tiger_id': null,
        'candidate_common_name': null,
        'tiger_sex': null,
        'tiger_status': null,
        'is_vaccinated': null,
        'health_status': null,
        'medical_notes': null,
        'notes': null,
        'identity_similarity': null,
        'match_threshold': reidMatchThreshold,
        'catalog_modality': normalizedModality,
        'matched': false,
        'needs_review': false,
        'top_matches': <Map<String, dynamic>>[],
      };
    }

    // Prioritize candidate:
    // If best overall is a confident match (>= reidMatchThreshold), use it (or flank match if within 0.05).
    // If bestFlankMatch meets the acceptance threshold and is within 0.05 of bestOverall, prefer it.
    Map<String, dynamic> selected;
    if (bestFlankMatch != null &&
        bestFlankSimilarity >= reidMatchThreshold &&
        (bestOverallSimilarity - bestFlankSimilarity) <= 0.05) {
      selected = bestFlankMatch;
    } else {
      selected = bestOverall;
    }

    final topSim = selected['cosine_similarity'] as double;
    final isMatch = topSim >= reidMatchThreshold;
    final needsReview = !isMatch;

    // Sort all candidates descending by cosine similarity for Top-3
    scoredCandidates.sort(
      (a, b) => (b['cosine_similarity'] as double).compareTo(
        a['cosine_similarity'] as double,
      ),
    );

    // Group by unique tiger_id so Top-3 displays 3 distinct tiger individuals
    final uniqueTigers = <String, Map<String, dynamic>>{};
    for (final c in scoredCandidates) {
      final tid = c['candidate_tiger_id'] as String;
      if (!uniqueTigers.containsKey(tid)) {
        uniqueTigers[tid] = c;
      }
      if (uniqueTigers.length >= 3) break;
    }

    final topMatches = <Map<String, dynamic>>[];
    var rank = 1;
    for (final c in uniqueTigers.values) {
      final sim = c['cosine_similarity'] as double;
      final tid = c['candidate_tiger_id'] as String;
      final flank = (c['profile_flank'] as String?)?.toUpperCase() ?? '';

      final gRows = await db.query(
        'exemplar_gallery',
        columns: ['image_path'],
        where: 'LOWER(TRIM(tiger_id)) = LOWER(TRIM(?)) AND UPPER(flank_side) = ?',
        whereArgs: [tid, flank],
        orderBy: 'is_primary DESC, exemplar_id DESC',
        limit: 1,
      );
      var imgPath = gRows.isNotEmpty ? gRows.first['image_path'] as String? : null;

      // Fallback: check any flank for this tiger in exemplar_gallery if specific flank not found
      if (imgPath == null || imgPath.isEmpty) {
        final anyRows = await db.query(
          'exemplar_gallery',
          columns: ['image_path'],
          where: 'LOWER(TRIM(tiger_id)) = LOWER(TRIM(?))',
          whereArgs: [tid],
          orderBy: 'is_primary DESC, exemplar_id DESC',
          limit: 1,
        );
        imgPath = anyRows.isNotEmpty ? anyRows.first['image_path'] as String? : null;
      }

      final resolvedImgPath = resolveTigerPhotoAsset(
        tigerId: tid,
        commonName: c['candidate_common_name'] as String?,
        dbPath: imgPath,
        flankSide: flank,
      );

      topMatches.add({
        'rank': rank++,
        'tiger_id': c['candidate_tiger_id'],
        'common_name': c['candidate_common_name'],
        'similarity': sim,
        'profile_flank': c['profile_flank'],
        'tiger_sex': c['tiger_sex'],
        'status': sim >= reidMatchThreshold ? 'VERIFIED' : 'REVIEW',
        'catalog_image_path': resolvedImgPath,
      });
    }

    // Retrieve exemplar gallery image for top candidate
    String? catalogImagePath = topMatches.isNotEmpty
        ? topMatches.first['catalog_image_path'] as String?
        : null;

    if (catalogImagePath == null || catalogImagePath.isEmpty) {
      final selectedTid = selected['candidate_tiger_id'] as String?;
      if (selectedTid != null) {
        final rawImg = await getExemplarImageForTiger(
          selectedTid,
          flankSide: selected['profile_flank'] as String?,
        );
        catalogImagePath = resolveTigerPhotoAsset(
          tigerId: selectedTid,
          commonName: selected['candidate_common_name'] as String?,
          dbPath: rawImg,
          flankSide: selected['profile_flank'] as String?,
        );
      }
    }

    // Retrieve source_image_name from biometric_profiles for the selected candidate
    String? sourceImageName;
    final selectedProfileId = selected['profile_id'];
    if (selectedProfileId != null) {
      final srcRows = await db.query(
        'biometric_profiles',
        columns: ['source_image_name'],
        where: 'profile_id = ?',
        whereArgs: [selectedProfileId],
        limit: 1,
      );
      if (srcRows.isNotEmpty) {
        sourceImageName = srcRows.first['source_image_name'] as String?;
      }
    }

    debugPrint(
      '[REID-MATCH] Scored ${scoredCandidates.length} profiles. '
      'Top candidate=${selected['candidate_tiger_id']} (${selected['candidate_common_name']}), '
      'profile_flank=${selected['profile_flank']}, '
      'cosine_similarity=${topSim.toStringAsFixed(4)}, '
      'threshold=$reidMatchThreshold, isMatch=$isMatch, needsReview=$needsReview, '
      'catalog_image_path=$catalogImagePath, source_image_name=$sourceImageName.',
    );

    return {
      'profile_id': selected['profile_id'],
      'candidate_tiger_id': selected['candidate_tiger_id'],
      'candidate_common_name': selected['candidate_common_name'],
      'tiger_id': isMatch ? selected['candidate_tiger_id'] : null,
      'common_name': isMatch ? selected['candidate_common_name'] : null,
      'tiger_sex': isMatch ? selected['tiger_sex'] : null,
      'tiger_status': isMatch ? selected['tiger_status'] : null,
      'is_vaccinated': isMatch ? selected['is_vaccinated'] : null,
      'health_status': isMatch ? selected['health_status'] : null,
      'medical_notes': isMatch ? selected['medical_notes'] : null,
      'notes': isMatch ? selected['notes'] : null,
      'profile_flank': selected['profile_flank'],
      'catalog_modality': normalizedModality,
      'catalog_image_path': catalogImagePath,
      'source_image_name': sourceImageName,
      'cosine_similarity': topSim,
      'identity_similarity': topSim,
      'match_threshold': reidMatchThreshold,
      'matched': isMatch,
      'needs_review': needsReview,
      'top_matches': topMatches,
    };
  }

  static Future<int> updateTigerMasterRecord({
    required String tigerId,
    required String commonName,
    required String sex,
    required String status,
    required String healthStatus,
    required bool isVaccinated,
    String? medicalNotes,
    String? notes,
  }) async {
    try {
      final db = await database;
      final cleanId = tigerId.trim();

      // Normalize status
      String normalizedStatus = status.trim().toUpperCase();
      if (normalizedStatus.startsWith('ACTIVE')) {
        normalizedStatus = 'ACTIVE';
      } else if (normalizedStatus.startsWith('DISPLACED')) {
        normalizedStatus = 'DISPLACED';
      } else if (normalizedStatus.startsWith('MISSING')) {
        normalizedStatus = 'MISSING';
      } else if (normalizedStatus.startsWith('DECEASED')) {
        normalizedStatus = 'DECEASED';
      } else if (normalizedStatus.startsWith('INACTIVE')) {
        normalizedStatus = 'INACTIVE';
      } else if (normalizedStatus.contains('OBSERVATION')) {
        normalizedStatus = 'UNDER OBSERVATION';
      }

      // Normalize biological sex
      String normalizedSex = sex.trim().toUpperCase();
      if (normalizedSex.contains('MALE') && !normalizedSex.contains('FE')) {
        normalizedSex = 'MALE';
      } else if (normalizedSex.contains('FEMALE')) {
        normalizedSex = 'FEMALE';
      } else {
        normalizedSex = 'UNKNOWN';
      }

      // Normalize health condition
      String normalizedHealth = healthStatus.trim().toUpperCase();
      if (normalizedHealth.contains('HEALTHY')) {
        normalizedHealth = 'HEALTHY';
      } else if (normalizedHealth.contains('INJURED')) {
        normalizedHealth = 'INJURED';
      } else if (normalizedHealth.contains('SICK')) {
        normalizedHealth = 'SICK';
      } else {
        normalizedHealth = 'HEALTHY';
      }

      var count = await db.update(
        'tigers',
        {
          'common_name': commonName.trim(),
          'sex': normalizedSex,
          'status': normalizedStatus,
          'health_status': normalizedHealth,
          'is_vaccinated': isVaccinated ? 1 : 0,
          'medical_notes': medicalNotes?.trim() ?? '',
          'notes': notes?.trim() ?? '',
          'sync_status': 'LOCAL',
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'LOWER(TRIM(tiger_id)) = LOWER(TRIM(?))',
        whereArgs: [cleanId],
      );

      // If no existing record was matched, insert it as a fallback so user updates are never lost
      if (count == 0) {
        debugPrint(
          '[SQLite] updateTigerMasterRecord matched 0 rows for $cleanId; inserting master record.',
        );
        await db.insert(
          'tigers',
          {
            'tiger_id': cleanId,
            'common_name': commonName.trim(),
            'sex': normalizedSex,
            'first_recorded_date':
                DateTime.now().toIso8601String().split('T').first,
            'status': normalizedStatus,
            'health_status': normalizedHealth,
            'is_vaccinated': isVaccinated ? 1 : 0,
            'medical_notes': medicalNotes?.trim() ?? '',
            'notes': notes?.trim() ?? '',
            'sync_status': 'LOCAL',
            'created_at': DateTime.now().toIso8601String(),
            'updated_at': DateTime.now().toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        count = 1;
      }

      debugPrint(
        '[SQLite] updateTigerMasterRecord for $cleanId: $count persisted.',
      );
      tigersRevision.value++;
      return count;
    } catch (e) {
      debugPrint('DatabaseService.updateTigerMasterRecord error: $e');
      rethrow;
    }
  }

  static Future<void> registerNewTiger({
    required String tigerId,
    required String commonName,
    required String sex,
    required String status,
    required String healthStatus,
    required bool isVaccinated,
    String? medicalNotes,
    String? notes,
    List<double>? embedding,
    String? flankSide,
    String? sourceImagePath,
  }) async {
    try {
      String normalizedStatus = status.trim().toUpperCase();
      if (normalizedStatus.startsWith('ACTIVE')) {
        normalizedStatus = 'ACTIVE';
      } else if (normalizedStatus.startsWith('DISPLACED')) {
        normalizedStatus = 'DISPLACED';
      } else if (normalizedStatus.startsWith('MISSING')) {
        normalizedStatus = 'MISSING';
      } else if (normalizedStatus.startsWith('DECEASED')) {
        normalizedStatus = 'DECEASED';
      } else if (normalizedStatus.startsWith('INACTIVE')) {
        normalizedStatus = 'INACTIVE';
      } else if (normalizedStatus.contains('OBSERVATION')) {
        normalizedStatus = 'UNDER OBSERVATION';
      }

      String normalizedSex = sex.trim().toUpperCase();
      if (normalizedSex.contains('MALE') && !normalizedSex.contains('FE')) {
        normalizedSex = 'MALE';
      } else if (normalizedSex.contains('FEMALE')) {
        normalizedSex = 'FEMALE';
      } else {
        normalizedSex = 'UNKNOWN';
      }

      String normalizedHealth = healthStatus.trim().toUpperCase();
      if (normalizedHealth.contains('HEALTHY')) {
        normalizedHealth = 'HEALTHY';
      } else if (normalizedHealth.contains('INJURED')) {
        normalizedHealth = 'INJURED';
      } else if (normalizedHealth.contains('SICK')) {
        normalizedHealth = 'SICK';
      } else {
        normalizedHealth = 'HEALTHY';
      }

      final db = await database;
      await db.transaction((txn) async {
        await txn.insert(
          'tigers',
          {
            'tiger_id': tigerId.trim(),
            'common_name': commonName.trim(),
            'sex': normalizedSex,
            'first_recorded_date':
                DateTime.now().toIso8601String().split('T').first,
            'status': normalizedStatus,
            'health_status': normalizedHealth,
            'is_vaccinated': isVaccinated ? 1 : 0,
            'medical_notes': medicalNotes?.trim() ?? '',
            'notes': notes?.trim() ?? '',
            'sync_status': 'LOCAL',
            'created_at': DateTime.now().toIso8601String(),
            'updated_at': DateTime.now().toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );

        if (embedding != null && embedding.length == 512) {
          final normalizedFlank =
              (flankSide != null && flankSide.toUpperCase() == 'RIGHT')
                  ? 'RIGHT'
                  : 'LEFT';
          final embeddingBlob = encodeFloat32Embedding(embedding);
          await txn.insert('biometric_profiles', {
            'tiger_id': tigerId,
            'flank_side': normalizedFlank,
            'embedding_blob': embeddingBlob,
            'source_image_name': sourceImagePath != null
                ? basename(sourceImagePath)
                : 'field_encounter.jpg',
            'quality_score': 0.95,
            'is_canonical': 1,
            'created_at': DateTime.now().toIso8601String(),
          });

          if (sourceImagePath != null && sourceImagePath.isNotEmpty) {
            await txn.insert('exemplar_gallery', {
              'tiger_id': tigerId,
              'image_path': sourceImagePath,
              'flank_side': normalizedFlank,
              'modality': 'RGB_DAY',
              'sharpness_score': 0.95,
              'is_primary': 1,
              'created_at': DateTime.now().toIso8601String(),
            });
          }
        }
      });
      debugPrint('[SQLite] Registered new tiger: $tigerId ($commonName)');
      tigersRevision.value++;
    } catch (e) {
      debugPrint('DatabaseService.registerNewTiger error: $e');
      rethrow;
    }
  }

  static Future<List<Map<String, dynamic>>> getBiometricProfilesForTiger(
    String tigerId,
  ) async {
    try {
      final db = await database;
      return await db.query(
        'biometric_profiles',
        where: 'tiger_id = ?',
        whereArgs: [tigerId],
      );
    } catch (e) {
      debugPrint('DatabaseService.getBiometricProfilesForTiger error: $e');
      return const [];
    }
  }

  static Future<String?> getExemplarImageForTiger(
    String tigerId, {
    String? flankSide,
  }) async {
    try {
      final db = await database;
      final cleanId = tigerId.trim();
      final normalizedFlank = flankSide?.trim().toUpperCase();

      List<Map<String, dynamic>> rows;
      if (normalizedFlank != null && normalizedFlank.isNotEmpty) {
        rows = await db.query(
          'exemplar_gallery',
          columns: ['image_path'],
          where: 'LOWER(TRIM(tiger_id)) = LOWER(TRIM(?)) AND UPPER(flank_side) = ?',
          whereArgs: [cleanId, normalizedFlank],
          orderBy: 'is_primary DESC, exemplar_id DESC',
          limit: 1,
        );
      } else {
        rows = await db.query(
          'exemplar_gallery',
          columns: ['image_path'],
          where: 'LOWER(TRIM(tiger_id)) = LOWER(TRIM(?))',
          whereArgs: [cleanId],
          orderBy: 'is_primary DESC, exemplar_id DESC',
          limit: 1,
        );
      }

      final path = rows.isNotEmpty ? rows.first['image_path'] as String? : null;
      return resolveTigerPhotoAsset(
        tigerId: cleanId,
        dbPath: path,
        flankSide: normalizedFlank,
      );
    } catch (e) {
      debugPrint('DatabaseService.getExemplarImageForTiger error: $e');
      return resolveTigerPhotoAsset(tigerId: tigerId, flankSide: flankSide);
    }
  }

  // --- Delta Sync Helpers ---
  static Future<List<Map<String, dynamic>>> getUnsyncedSightings() async {
    try {
      final db = await database;
      return await db.rawQuery('''
        SELECT sighting_id, tiger_id, station_id, image_filename,
               sighting_timestamp, flank_detected, confidence_score,
               verified_flag, sync_status, created_at, suggested_tiger_id, notes
        FROM sightings_log
        WHERE UPPER(TRIM(sync_status)) = 'LOCAL' OR UPPER(TRIM(sync_status)) = 'PENDING'
        ORDER BY sighting_id ASC
      ''');
    } catch (e) {
      debugPrint('DatabaseService.getUnsyncedSightings error: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getModifiedTigersForSync({
    String? sinceTimestamp,
  }) async {
    try {
      final db = await database;
      // First, query records where sync_status is explicitly 'LOCAL'
      try {
        final localTigers = await db.rawQuery('''
          SELECT * FROM tigers
          WHERE UPPER(TRIM(COALESCE(sync_status, ''))) = 'LOCAL'
          ORDER BY tiger_id ASC
        ''');
        if (localTigers.isNotEmpty) {
          return localTigers;
        }
      } catch (_) {}

      // Fallback: check updated_at or is_vaccinated
      if (sinceTimestamp != null && sinceTimestamp.isNotEmpty) {
        return await db.query(
          'tigers',
          where: 'updated_at >= ?',
          whereArgs: [sinceTimestamp],
          orderBy: 'tiger_id ASC',
        );
      } else {
        return await db.query(
          'tigers',
          where: 'is_vaccinated = 1 OR notes != "" OR medical_notes != ""',
          orderBy: 'tiger_id ASC',
        );
      }
    } catch (e) {
      debugPrint('DatabaseService.getModifiedTigersForSync error: $e');
      return [];
    }
  }

  static Future<int> markTigersAsSynced(List<String> tigerIds) async {
    if (tigerIds.isEmpty) return 0;
    try {
      final db = await database;
      final placeholders = List.filled(tigerIds.length, '?').join(',');
      final count = await db.rawUpdate(
        'UPDATE tigers SET sync_status = ? WHERE tiger_id IN ($placeholders)',
        ['SYNCED_DESKTOP', ...tigerIds],
      );
      if (count > 0) {
        tigersRevision.value++;
      }
      return count;
    } catch (e) {
      debugPrint('DatabaseService.markTigersAsSynced error: $e');
      return 0;
    }
  }

  static Future<Map<String, int>> getPendingSyncCounts() async {
    try {
      final db = await database;
      final sightingsCountRes = await db.rawQuery('''
        SELECT COUNT(*) as cnt FROM sightings_log
        WHERE UPPER(TRIM(COALESCE(sync_status, ''))) = 'LOCAL' OR UPPER(TRIM(COALESCE(sync_status, ''))) = 'PENDING'
      ''');
      final sightingsCount = Sqflite.firstIntValue(sightingsCountRes) ?? 0;

      var tigersCount = 0;
      try {
        final tigersCountRes = await db.rawQuery('''
          SELECT COUNT(*) as cnt FROM tigers
          WHERE UPPER(TRIM(COALESCE(sync_status, ''))) = 'LOCAL'
        ''');
        tigersCount = Sqflite.firstIntValue(tigersCountRes) ?? 0;
      } catch (_) {}

      return {
        'sightings': sightingsCount,
        'tigers': tigersCount,
        'total': sightingsCount + tigersCount,
      };
    } catch (e) {
      debugPrint('DatabaseService.getPendingSyncCounts error: $e');
      return {'sightings': 0, 'tigers': 0, 'total': 0};
    }
  }

  static Future<int> markSightingsAsSynced(List<int> sightingIds) async {
    if (sightingIds.isEmpty) return 0;
    try {
      final db = await database;
      final placeholders = List.filled(sightingIds.length, '?').join(',');
      final count = await db.rawUpdate(
        'UPDATE sightings_log SET sync_status = ? WHERE sighting_id IN ($placeholders)',
        ['SYNCED_DESKTOP', ...sightingIds],
      );
      if (count > 0) {
        sightingsRevision.value++;
      }
      return count;
    } catch (e) {
      debugPrint('DatabaseService.markSightingsAsSynced error: $e');
      return 0;
    }
  }

  static Future<Map<String, int>> upsertSyncPullData({
    List<Map<String, dynamic>>? tigers,
    List<Map<String, dynamic>>? biometricProfiles,
    List<Map<String, dynamic>>? exemplarGallery,
    List<Map<String, dynamic>>? sightingsLog,
  }) async {
    final db = await database;
    var tigersCount = 0;
    var profilesCount = 0;
    var exemplarsCount = 0;
    var sightingsCount = 0;

    await db.transaction((txn) async {
      // 1. Upsert Tigers
      if (tigers != null) {
        for (final t in tigers) {
          final tid = (t['tiger_id'] as String?)?.trim();
          if (tid == null || tid.isEmpty) continue;

          final row = <String, dynamic>{
            'tiger_id': tid,
            'common_name': t['common_name']?.toString().trim() ?? 'Unknown',
            'sex': (t['sex']?.toString().toUpperCase() == 'MALE' ||
                    t['sex']?.toString().toUpperCase() == 'FEMALE')
                ? t['sex'].toString().toUpperCase()
                : 'UNKNOWN',
            'first_recorded_date': t['first_recorded_date']?.toString() ??
                DateTime.now().toIso8601String().split('T').first,
            'status': t['status']?.toString().toUpperCase() ?? 'ACTIVE',
            'notes': t['notes']?.toString() ?? '',
            'is_vaccinated': (t['is_vaccinated'] == 1 || t['is_vaccinated'] == true) ? 1 : 0,
            'health_status': t['health_status']?.toString() ?? 'HEALTHY',
            'medical_notes': t['medical_notes']?.toString() ?? '',
            'created_at': t['created_at']?.toString() ?? DateTime.now().toIso8601String(),
            'updated_at': t['updated_at']?.toString() ?? DateTime.now().toIso8601String(),
          };

          await txn.insert(
            'tigers',
            row,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          tigersCount++;
        }
      }

      // 2. Upsert Biometric Profiles
      if (biometricProfiles != null) {
        for (final p in biometricProfiles) {
          final tid = (p['tiger_id'] as String?)?.trim();
          if (tid == null || tid.isEmpty) continue;

          Uint8List? blob;
          final rawBlob = p['embedding_blob'];
          final rawEmbedding = p['embedding'];
          final rawBase64 = p['embedding_base64'];

          if (rawBlob is Uint8List) {
            blob = rawBlob;
          } else if (rawBlob is List<int>) {
            blob = Uint8List.fromList(rawBlob);
          } else if (rawBase64 is String && rawBase64.isNotEmpty) {
            try {
              blob = base64Decode(rawBase64);
            } catch (_) {}
          } else if (rawEmbedding is List && rawEmbedding.length == 512) {
            final doubleList = rawEmbedding.map((e) => (e as num).toDouble()).toList();
            blob = encodeFloat32Embedding(doubleList);
          }

          if (blob == null || blob.lengthInBytes != 512 * 4) {
            debugPrint('[Sync] Skipping profile for $tid: invalid embedding data');
            continue;
          }

          final flank = (p['flank_side']?.toString().toUpperCase() == 'RIGHT')
              ? 'RIGHT'
              : 'LEFT';

          final profileRow = <String, dynamic>{
            'tiger_id': tid,
            'flank_side': flank,
            'embedding_blob': blob,
            'source_image_name': p['source_image_name']?.toString() ?? 'catalog.jpg',
            'quality_score': (p['quality_score'] as num?)?.toDouble() ?? 0.95,
            'is_canonical': (p['is_canonical'] == 1 || p['is_canonical'] == true) ? 1 : 0,
            'created_at': p['created_at']?.toString() ?? DateTime.now().toIso8601String(),
          };

          if (p['profile_id'] != null && (p['profile_id'] as num) > 0) {
            profileRow['profile_id'] = p['profile_id'];
          }

          await txn.insert(
            'biometric_profiles',
            profileRow,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          profilesCount++;
        }
      }

      // 3. Upsert Exemplar Gallery
      if (exemplarGallery != null) {
        for (final eg in exemplarGallery) {
          final tid = (eg['tiger_id'] as String?)?.trim();
          final imgPath = (eg['image_path'] as String?)?.trim();
          if (tid == null || tid.isEmpty || imgPath == null || imgPath.isEmpty) continue;

          final flank = (eg['flank_side']?.toString().toUpperCase() == 'RIGHT')
              ? 'RIGHT'
              : 'LEFT';
          final modality = (eg['modality']?.toString().toUpperCase() == 'IR_NIGHT')
              ? 'IR_NIGHT'
              : 'RGB_DAY';

          final egRow = <String, dynamic>{
            'tiger_id': tid,
            'image_path': imgPath,
            'flank_side': flank,
            'modality': modality,
            'sharpness_score': (eg['sharpness_score'] as num?)?.toDouble() ?? 0.90,
            'is_primary': (eg['is_primary'] == 1 || eg['is_primary'] == true) ? 1 : 0,
            'created_at': eg['created_at']?.toString() ?? DateTime.now().toIso8601String(),
          };

          if (eg['exemplar_id'] != null && (eg['exemplar_id'] as num) > 0) {
            egRow['exemplar_id'] = eg['exemplar_id'];
          }

          await txn.insert(
            'exemplar_gallery',
            egRow,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          exemplarsCount++;
        }
      }

      // 4. Upsert Sightings Log (Historical)
      if (sightingsLog != null) {
        for (final s in sightingsLog) {
          final stationId = s['station_id']?.toString().trim();
          final timestamp = s['sighting_timestamp']?.toString().trim();
          if (stationId == null || stationId.isEmpty || timestamp == null || timestamp.isEmpty) continue;

          final sRow = <String, dynamic>{
            'tiger_id': s['tiger_id']?.toString().trim(),
            'station_id': stationId,
            'image_filename': s['image_filename']?.toString().trim() ?? 'sighting.jpg',
            'sighting_timestamp': timestamp,
            'flank_detected': s['flank_detected']?.toString().toUpperCase() ?? 'UNKNOWN',
            'confidence_score': (s['confidence_score'] as num?)?.toDouble() ?? 0.85,
            'verified_flag': (s['verified_flag'] == 1 || s['verified_flag'] == true) ? 1 : 0,
            'sync_status': 'SYNCED_DESKTOP',
            'suggested_tiger_id': s['suggested_tiger_id']?.toString().trim(),
            'notes': s['notes']?.toString() ?? '',
            'created_at': s['created_at']?.toString() ?? DateTime.now().toIso8601String(),
          };

          if (s['sighting_id'] != null && (s['sighting_id'] as num) > 0) {
            sRow['sighting_id'] = s['sighting_id'];
          }

          await txn.insert(
            'sightings_log',
            sRow,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          sightingsCount++;
        }
      }
    });

    if (tigersCount > 0 || profilesCount > 0) {
      tigersRevision.value++;
    }
    if (sightingsCount > 0) {
      sightingsRevision.value++;
    }

    return {
      'tigers': tigersCount,
      'profiles': profilesCount,
      'exemplars': exemplarsCount,
      'sightings': sightingsCount,
    };
  }

  static Future<int> updateExemplarLocalPath(int exemplarId, String localPath) async {
    try {
      final db = await database;
      return await db.update(
        'exemplar_gallery',
        {'image_path': localPath.trim()},
        where: 'exemplar_id = ?',
        whereArgs: [exemplarId],
      );
    } catch (e) {
      debugPrint('DatabaseService.updateExemplarLocalPath error: $e');
      return 0;
    }
  }
}
