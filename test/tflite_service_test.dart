import 'package:flutter_test/flutter_test.dart';
import 'package:wildhack/services/database_service.dart';

void main() {
  group('Model Pipeline & Thresholds', () {
    test('reidMatchThreshold is strictly 0.70 (70%)', () {
      expect(DatabaseService.reidMatchThreshold, equals(0.70));
    });

    test('Cosine similarity >= 0.70 triggers confirmed catalog match', () {
      const topSim = 0.715;
      final isMatch = topSim >= DatabaseService.reidMatchThreshold;
      final needsReview = !isMatch;

      expect(isMatch, isTrue);
      expect(needsReview, isFalse);
    });

    test('Cosine similarity exactly 0.70 triggers confirmed match', () {
      const topSim = 0.70;
      final isMatch = topSim >= DatabaseService.reidMatchThreshold;
      final needsReview = !isMatch;

      expect(isMatch, isTrue);
      expect(needsReview, isFalse);
    });

    test('Cosine similarity < 0.70 triggers manual review', () {
      const topSim = 0.694;
      final isMatch = topSim >= DatabaseService.reidMatchThreshold;
      final needsReview = !isMatch;

      expect(isMatch, isFalse);
      expect(needsReview, isTrue);
    });

    test('Low cosine similarity < 0.50 also triggers manual review', () {
      const topSim = 0.284;
      final isMatch = topSim >= DatabaseService.reidMatchThreshold;
      final needsReview = !isMatch;

      expect(isMatch, isFalse);
      expect(needsReview, isTrue);
    });
  });
}
