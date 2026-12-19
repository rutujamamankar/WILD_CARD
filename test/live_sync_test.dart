import 'package:flutter_test/flutter_test.dart';
import 'package:wildhack/services/database_service.dart';
import 'package:wildhack/screens/tiger_registry_page.dart';
import 'package:wildhack/screens/field_sync_page.dart';

void main() {
  group('Live Reactive Database Notifiers', () {
    test('TigerRegistryPage revision increments on reloadRecords', () {
      final initial = TigerRegistryPage.revision.value;
      TigerRegistryPage.reloadRecords();
      expect(TigerRegistryPage.revision.value, initial + 1);
    });

    test('FieldSyncPage revision increments on reloadRecords', () {
      final initial = FieldSyncPage.revision.value;
      FieldSyncPage.reloadRecords();
      expect(FieldSyncPage.revision.value, initial + 1);
    });

    test('DatabaseService tigersRevision and sightingsRevision notify listeners', () {
      int tigerRevisions = 0;
      int sightingRevisions = 0;

      void onTiger() => tigerRevisions++;
      void onSighting() => sightingRevisions++;

      DatabaseService.tigersRevision.addListener(onTiger);
      DatabaseService.sightingsRevision.addListener(onSighting);

      DatabaseService.tigersRevision.value++;
      DatabaseService.sightingsRevision.value++;

      expect(tigerRevisions, 1);
      expect(sightingRevisions, 1);

      DatabaseService.tigersRevision.removeListener(onTiger);
      DatabaseService.sightingsRevision.removeListener(onSighting);
    });
  });

  group('Sequential Tiger ID Auto-Increment', () {
    test('returns T-01 when database or list has no existing records', () {
      final nextId = DatabaseService.computeNextTigerIdFromExisting([]);
      expect(nextId, 'T-01');
    });

    test('generates T-57 when existing roster contains T-01 through T-56', () {
      final existingIds = List.generate(56, (i) {
        final num = i + 1;
        return num < 10 ? 'T-0$num' : 'T-$num';
      });
      final nextId = DatabaseService.computeNextTigerIdFromExisting(existingIds);
      expect(nextId, 'T-57');
    });

    test('handles gaps and non-standard identifiers, picking max number + 1', () {
      final existing = ['T-05', 'T-22', 'W-89', 'T-44'];
      final nextId = DatabaseService.computeNextTigerIdFromExisting(existing);
      expect(nextId, 'T-90');
    });

    test('pads single digits with zero (e.g. 8 -> T-09)', () {
      final existing = ['T-01', 'T-08'];
      final nextId = DatabaseService.computeNextTigerIdFromExisting(existing);
      expect(nextId, 'T-09');
    });
  });
}
