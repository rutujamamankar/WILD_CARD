import 'package:flutter_test/flutter_test.dart';
import 'package:wildhack/services/database_service.dart';

void main() {
  group('DatabaseService.resolveTigerPhotoAsset', () {
    test('resolves known tiger ID to exact asset photo', () {
      expect(
        DatabaseService.resolveTigerPhotoAsset(tigerId: 'T-01'),
        'assets/tiger_db_photo/T-54_Matkasur_LEFT.jpg',
      );
      expect(
        DatabaseService.resolveTigerPhotoAsset(tigerId: 'T-02'),
        'assets/tiger_db_photo/T-12_Maya_LEFT.jpg',
      );
      expect(
        DatabaseService.resolveTigerPhotoAsset(tigerId: 'T-05'),
        'assets/tiger_db_photo/T-15_Wagdoh_RIGHT.jpg',
      );
      expect(
        DatabaseService.resolveTigerPhotoAsset(tigerId: 'T-50'),
        'assets/tiger_db_photo/T-03_Yuvraj_LEFT.jpg',
      );
    });

    test('resolves known common name to exact asset photo', () {
      expect(
        DatabaseService.resolveTigerPhotoAsset(commonName: 'Maya'),
        'assets/tiger_db_photo/T-12_Maya_LEFT.jpg',
      );
      expect(
        DatabaseService.resolveTigerPhotoAsset(commonName: 'wagdoh'),
        'assets/tiger_db_photo/T-15_Wagdoh_RIGHT.jpg',
      );
      expect(
        DatabaseService.resolveTigerPhotoAsset(commonName: 'Matkasur'),
        'assets/tiger_db_photo/T-54_Matkasur_LEFT.jpg',
      );
    });

    test('maps relative catalog path containing tiger ID', () {
      expect(
        DatabaseService.resolveTigerPhotoAsset(
          dbPath: 'data/catalog/T-05/left_primary.jpg',
        ),
        'assets/tiger_db_photo/T-15_Wagdoh_RIGHT.jpg',
      );
    });

    test('ignores generic placeholder and falls back to tiger ID resolution', () {
      expect(
        DatabaseService.resolveTigerPhotoAsset(
          tigerId: 'T-02',
          dbPath: 'assets/images/tiger.jpeg',
        ),
        'assets/tiger_db_photo/T-12_Maya_LEFT.jpg',
      );
    });

    test('returns direct asset path if already valid assets/tiger_db_photo path', () {
      expect(
        DatabaseService.resolveTigerPhotoAsset(
          dbPath: 'assets/tiger_db_photo/T-12_Maya_LEFT.jpg',
        ),
        'assets/tiger_db_photo/T-12_Maya_LEFT.jpg',
      );
    });

    test('resolves relative tiger_db_photo path by prepending assets/', () {
      expect(
        DatabaseService.resolveTigerPhotoAsset(
          dbPath: 'tiger_db_photo/T-12_Maya_LEFT.jpg',
        ),
        'assets/tiger_db_photo/T-12_Maya_LEFT.jpg',
      );
    });

    test('preserves local device file paths', () {
      const devicePath = '/data/user/0/com.wildguard.wildhack/cache/custom_tiger.jpg';
      expect(
        DatabaseService.resolveTigerPhotoAsset(dbPath: devicePath),
        devicePath,
      );
    });

    test('all 50 catalog tigers T-01 to T-50 have valid distinct photo assets', () {
      final seenPhotos = <String>{};
      for (int i = 1; i <= 50; i++) {
        final tid = i < 10 ? 'T-0$i' : 'T-$i';
        final photo = DatabaseService.resolveTigerPhotoAsset(tigerId: tid);
        expect(photo, isNotNull, reason: '$tid must resolve to an asset photo');
        expect(photo!.startsWith('assets/tiger_db_photo/'), isTrue);
        seenPhotos.add(photo);
      }
      expect(seenPhotos.length, 50, reason: 'All 50 tigers must have unique photos');
    });

    test('returns null for unknown ID without valid dbPath', () {
      expect(
        DatabaseService.resolveTigerPhotoAsset(tigerId: 'UNKNOWN-999'),
        isNull,
      );
    });
  });
}
