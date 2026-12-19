import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:wildhack/services/database_service.dart';
import 'package:wildhack/services/tflite_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  test('runs TFLite encounter and only writes verified matches', () async {
    await TfliteService.loadModels();
    final database = await DatabaseService.database;
    final stations = await DatabaseService.getCameraStations();
    expect(stations, isNotEmpty);

    final galleryRows = await database.rawQuery('''
      SELECT bp.tiger_id, bp.flank_side, bp.embedding_blob,
             COALESCE(g.modality, 'RGB_DAY') AS modality
      FROM biometric_profiles AS bp
      LEFT JOIN exemplar_gallery AS g
        ON g.tiger_id = bp.tiger_id
       AND g.flank_side = bp.flank_side
       AND g.modality = 'RGB_DAY'
      ORDER BY bp.profile_id ASC, g.modality ASC
      LIMIT 1
    ''');
    expect(galleryRows, isNotEmpty);
    final knownProfile = galleryRows.first;
    final catalogEmbedding = DatabaseService.decodeFloat32Embedding(
      knownProfile['embedding_blob'],
    );
    final exactMatch = await DatabaseService.findBestTigerMatch(
      catalogEmbedding,
      flankSide: knownProfile['flank_side']! as String,
      modality: knownProfile['modality']! as String,
    );
    expect(exactMatch['tiger_id'], knownProfile['tiger_id']);
    expect(exactMatch['identity_similarity'], closeTo(1.0, 0.0001));
    final matchedTiger = await DatabaseService.getTigerById(
      knownProfile['tiger_id']! as String,
    );
    expect(exactMatch['common_name'], matchedTiger?['common_name']);
    expect(exactMatch['tiger_sex'], matchedTiger?['sex']);
    expect(exactMatch['tiger_status'], matchedTiger?['status']);
    debugPrint(
      '[VALIDATION] Exact SQLite catalog-vector match: '
      '${exactMatch['candidate_tiger_id']} '
      '${exactMatch['candidate_common_name']} '
      'cosine=${exactMatch['identity_similarity']}.',
    );

    const realWorldSimilarity = 0.724;
    final catalogNorm = math.sqrt(
      catalogEmbedding.fold<double>(0, (sum, value) => sum + value * value),
    );
    final unitCatalog = catalogEmbedding
        .map((value) => value / catalogNorm)
        .toList();
    final orthogonalSeed = List<double>.generate(
      unitCatalog.length,
      (index) => math.sin((index + 1) * 12.9898),
    );
    final projection = unitCatalog.indexed.fold<double>(
      0,
      (sum, entry) => sum + entry.$2 * orthogonalSeed[entry.$1],
    );
    final orthogonal = List<double>.generate(
      unitCatalog.length,
      (index) => orthogonalSeed[index] - projection * unitCatalog[index],
    );
    final orthogonalNorm = math.sqrt(
      orthogonal.fold<double>(0, (sum, value) => sum + value * value),
    );
    final boundaryEmbedding = List<double>.generate(
      unitCatalog.length,
      (index) =>
          realWorldSimilarity * unitCatalog[index] +
          math.sqrt(1 - realWorldSimilarity * realWorldSimilarity) *
              orthogonal[index] /
              orthogonalNorm,
    );
    final boundaryMatch = await DatabaseService.findBestTigerMatch(
      boundaryEmbedding,
      flankSide: knownProfile['flank_side']! as String,
      modality: knownProfile['modality']! as String,
    );
    expect(boundaryMatch['tiger_id'], knownProfile['tiger_id']);
    expect(
      boundaryMatch['identity_similarity'],
      closeTo(realWorldSimilarity, 0.0001),
    );
    expect(boundaryMatch['matched'], isTrue);
    debugPrint(
      '[VALIDATION] Similarity ${boundaryMatch['identity_similarity']} '
      'passes the ${boundaryMatch['match_threshold']} acceptance threshold.',
    );

    final unknownFlankMatch = await DatabaseService.findBestTigerMatch(
      catalogEmbedding,
      flankSide: 'OTHER',
      modality: knownProfile['modality']! as String,
    );
    expect(unknownFlankMatch['tiger_id'], knownProfile['tiger_id']);
    expect(unknownFlankMatch['profile_flank'], knownProfile['flank_side']);
    expect(unknownFlankMatch['identity_similarity'], closeTo(1.0, 0.0001));
    debugPrint(
      '[VALIDATION] Unknown-flank fallback selected '
      '${unknownFlankMatch['profile_flank']} profile for '
      '${unknownFlankMatch['tiger_id']}.',
    );

    final sampleBytes = await rootBundle.load('assets/images/tiger.png');
    final temporaryDirectory = await getTemporaryDirectory();
    final sampleFile = File(
      path.join(temporaryDirectory.path, 'tflite_validation_tiger.png'),
    );
    await sampleFile.writeAsBytes(
      sampleBytes.buffer.asUint8List(
        sampleBytes.offsetInBytes,
        sampleBytes.lengthInBytes,
      ),
      flush: true,
    );

    int? insertedSightingId;
    try {
      final result = await TfliteService.processEncounterPhoto(
        XFile(sampleFile.path),
        modality: 'RGB_DAY',
      );
      debugPrint(
        '[VALIDATION] Live model result: ${jsonEncode({...result, 'embedding': result['embedding'] == null ? null : '<${result['embedding_dimensions']} float values>'})}',
      );
      expect(
        result['status'],
        anyOf(
          'Inference completed: catalog match accepted',
          'Inference completed: no verified catalog match',
          'Tiger detected; no catalog match passed the two-flank fallback threshold',
          'No tiger detected',
        ),
      );
      if (result['detected'] == true) {
        expect(result['embedding_dimensions'], 512);
        expect(result['embedding_l2_norm'], isA<num>());
        expect(result['detection_box'], isA<Map>());
      }

      if (result['matched'] == true && result['tiger_id'] is String) {
        final stationId = stations.first['station_id']! as String;
        insertedSightingId = await DatabaseService.insertSighting({
          'tiger_id': result['tiger_id'],
          'station_id': stationId,
          'image_filename': path.basename(sampleFile.path),
          'sighting_timestamp': DateTime.now().toIso8601String(),
          'flank_detected': (result['flank'] as String).toUpperCase(),
          'confidence_score': (result['identity_similarity'] as num).toDouble(),
          'verified_flag': 1,
          'sync_status': 'LOCAL',
        });

        final sightings = await DatabaseService.getAllSightings();
        expect(
          sightings.any((row) => row['sighting_id'] == insertedSightingId),
          isTrue,
        );
        debugPrint(
          '[VALIDATION] SQLite read-back succeeded for '
          'sighting_id=$insertedSightingId.',
        );
      } else {
        expect(result['tiger_id'], isNull);
        debugPrint(
          '[VALIDATION] No unverified sighting row was written because '
          'the model did not accept a tiger identity.',
        );
      }
    } finally {
      if (insertedSightingId != null) {
        await database.delete(
          'sightings_log',
          where: 'sighting_id = ?',
          whereArgs: [insertedSightingId],
        );
      }
      if (await sampleFile.exists()) await sampleFile.delete();
      TfliteService.disposeModels();
    }
  });
}
