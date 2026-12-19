import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:wildhack/services/database_service.dart';

void main() {
  group('DatabaseService.decodeFloat32Embedding', () {
    test('decodes 512 little-endian float32 values', () {
      final bytes = Uint8List(512 * 4);
      final data = ByteData.sublistView(bytes);
      data.setFloat32(0, 0.25, Endian.little);
      data.setFloat32(4, -0.5, Endian.little);
      data.setFloat32(511 * 4, 1.0, Endian.little);

      final embedding = DatabaseService.decodeFloat32Embedding(bytes);

      expect(embedding, hasLength(512));
      expect(embedding[0], 0.25);
      expect(embedding[1], -0.5);
      expect(embedding[511], 1.0);
      expect(embedding[2], 0.0);
    });

    test('rejects blobs that are not exactly 2048 bytes', () {
      expect(
        () => DatabaseService.decodeFloat32Embedding(Uint8List(512 * 4 - 1)),
        throwsFormatException,
      );
    });

    test('rejects embeddings containing non-finite values', () {
      final bytes = Uint8List(512 * 4);
      ByteData.sublistView(bytes).setFloat32(0, double.nan, Endian.little);

      expect(
        () => DatabaseService.decodeFloat32Embedding(bytes),
        throwsFormatException,
      );
    });
  });

  group('DatabaseService.encodeFloat32Embedding', () {
    test('encodes 512 float values into 2048 little-endian bytes', () {
      final floats = List<double>.generate(512, (i) => i.toDouble());
      final bytes = DatabaseService.encodeFloat32Embedding(floats);

      expect(bytes.lengthInBytes, 2048);
      final decoded = DatabaseService.decodeFloat32Embedding(bytes);
      expect(decoded.length, 512);
      expect(decoded[0], 0.0);
      expect(decoded[1], 1.0);
      expect(decoded[511], 511.0);
    });

    test('rejects list with length != 512', () {
      expect(
        () => DatabaseService.encodeFloat32Embedding(List<double>.filled(511, 0.0)),
        throwsArgumentError,
      );
    });
  });
}
