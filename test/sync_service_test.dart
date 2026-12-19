import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wildhack/models/sync_models.dart';
import 'package:wildhack/services/sync_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('SyncModels & Configuration', () {
    test('SyncOptions defaults match expected ranger workflow', () {
      const options = SyncOptions();
      expect(options.pushHealthUpdates, isTrue);
      expect(options.pushSightings, isTrue);
      expect(options.pullMasterProfiles, isTrue);
      expect(options.pullGalleryPhotos, isTrue);
      expect(options.pullHistoricalSightings, isFalse);
    });

    test('SyncOptions copyWith and JSON round-trip correctly', () {
      final options = const SyncOptions().copyWith(
        pullHistoricalSightings: true,
        pushHealthUpdates: false,
      );
      expect(options.pullHistoricalSightings, isTrue);
      expect(options.pushHealthUpdates, isFalse);

      final json = options.toJson();
      final revived = SyncOptions.fromJson(json);
      expect(revived.pullHistoricalSightings, isTrue);
      expect(revived.pushHealthUpdates, isFalse);
      expect(revived.pushSightings, isTrue);
    });

    test('OfficeConfig computes baseUri and isPaired correctly', () {
      const unpaired = OfficeConfig(
        officeIp: '192.168.1.150',
        officePort: 8000,
        deviceId: 'TEST-DEV-01',
      );
      expect(unpaired.isPaired, isFalse);
      expect(unpaired.baseUri, 'http://192.168.1.150:8000');

      final paired = unpaired.copyWith(
        authToken: 'a'*64,
      );
      expect(paired.isPaired, isTrue);
      expect(paired.authToken, 'a'*64);
    });
  });

  group('Cryptographic Device Identity', () {
    test('generates persistent RFC 4122 v4 UUID format', () async {
      final id1 = await SyncService.getOrCreateDeviceId();
      expect(id1.length, 36);

      // Verify UUID v4 regex: 8-4-4-4-12 hex with '4' at pos 14 and variant '8','9','a','b' at pos 19
      final uuidRegex = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');
      expect(uuidRegex.hasMatch(id1), isTrue);

      // Calling again returns the exact same cached persistent ID
      final id2 = await SyncService.getOrCreateDeviceId();
      expect(id2, id1);
    });

    test('manages friendly device name', () async {
      final defaultName = await SyncService.getDeviceName();
      expect(defaultName, 'RANGER-MOBILE-01');

      await SyncService.setDeviceName('PATROL-UNIT-07');
      final updatedName = await SyncService.getDeviceName();
      expect(updatedName, 'PATROL-UNIT-07');
    });
  });

  group('Pairing API Integration', () {
    test('pairWithOffice sends expected JSON payload and persists 64-char token', () async {
      const mockToken = 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855';
      late String capturedBody;
      late String capturedPath;

      final mockClient = MockClient((request) async {
        capturedPath = request.url.path;
        capturedBody = request.body;
        if (request.url.path == '/api/v1/sync/pair') {
          return http.Response(
            jsonEncode({
              'status': 'success',
              'auth_token': mockToken,
              'device_id': 'TEST-DEV-ID',
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final token = await SyncService.pairWithOffice(
        '192.168.1.100',
        '849201',
        client: mockClient,
      );

      expect(token, mockToken);
      expect(capturedPath, '/api/v1/sync/pair');

      final bodyJson = jsonDecode(capturedBody) as Map<String, dynamic>;
      expect(bodyJson['pairing_code'], '849201');
      expect(bodyJson['device_name'], isNotEmpty);
      expect(bodyJson['device_id'], isNotEmpty);

      // Verify token persisted in config
      final config = await SyncService.getOfficeConfig();
      expect(config.isPaired, isTrue);
      expect(config.authToken, mockToken);
      expect(config.officeIp, '192.168.1.100');
    });

    test('pairWithOffice throws SyncAuthException on invalid pairing code (HTTP 403)', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({'detail': 'Invalid or expired pairing code'}),
          403,
          headers: {'content-type': 'application/json'},
        );
      });

      expect(
        () => SyncService.pairWithOffice('192.168.1.100', '000000', client: mockClient),
        throwsA(isA<SyncAuthException>()),
      );
    });

    test('unpair clears authentication token', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('wildcard_auth_token', 'sample_token');

      var config = await SyncService.getOfficeConfig();
      expect(config.isPaired, isTrue);

      await SyncService.unpair();
      config = await SyncService.getOfficeConfig();
      expect(config.isPaired, isFalse);
      expect(config.authToken, isNull);
    });
  });

  group('Authenticated Headers & 403 Token Revocation', () {
    test('executeSync throws SyncAuthException when device is unpaired', () async {
      expect(
        () => SyncService.executeSync(const SyncOptions()),
        throwsA(isA<SyncAuthException>()),
      );
    });

    test('executeSync passes X-Wildcard-Token and X-Device-ID headers', () async {
      const mockToken = 'test_token_64chars_abcdef1234567890abcdef1234567890abcdef1234567890';
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('wildcard_auth_token', mockToken);
      await prefs.setString('wildcard_office_ip', '192.168.1.100');

      final capturedHeaders = <String, String>{};

      final mockClient = MockClient((request) async {
        capturedHeaders.addAll(request.headers);
        if (request.url.path == '/api/v1/sync/pull') {
          return http.Response(
            jsonEncode({
              'tigers': [],
              'biometric_profiles': [],
              'exemplar_gallery': [],
              'sightings_log': [],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('OK', 200);
      });

      // Run pull only to verify headers
      final result = await SyncService.executeSync(
        const SyncOptions(
          pushHealthUpdates: false,
          pushSightings: false,
          pullGalleryPhotos: false,
        ),
        client: mockClient,
      );

      expect(result.success, isTrue);
      expect(capturedHeaders['X-Wildcard-Token'], mockToken);
      expect(capturedHeaders['X-Device-ID'], isNotEmpty);
    });

    test('executeSync handles HTTP 403 by revoking stored token and throwing SyncAuthException', () async {
      const mockToken = 'expired_or_revoked_token';
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('wildcard_auth_token', mockToken);

      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({'detail': 'Token revoked by administrator'}),
          403,
          headers: {'content-type': 'application/json'},
        );
      });

      await expectLater(
        () => SyncService.executeSync(
          const SyncOptions(
            pushHealthUpdates: false,
            pushSightings: false,
            pullGalleryPhotos: false,
          ),
          client: mockClient,
        ),
        throwsA(isA<SyncAuthException>()),
      );

      // Verify token was cleared from storage
      final config = await SyncService.getOfficeConfig();
      expect(config.isPaired, isFalse);
      expect(config.authToken, isNull);
    });
  });

  group('WildcardSyncClient Architecture & Endpoints', () {
    test('Base URL formatting handles various IP/port/scheme formats', () {
      expect(
        WildcardSyncClient.formatBaseUrl('10.39.230.165'),
        'http://10.39.230.165:8000',
      );
      expect(
        WildcardSyncClient.formatBaseUrl('192.168.43.1', port: 8080),
        'http://192.168.43.1:8080',
      );
      expect(
        WildcardSyncClient.formatBaseUrl('http://192.168.1.50:8000/'),
        'http://192.168.1.50:8000',
      );
      expect(
        WildcardSyncClient.formatBaseUrl('https://secure-workstation.lan'),
        'https://secure-workstation.lan',
      );
    });

    test('WildcardSyncClient.pair sends POST /api/v1/sync/pair and stores auth token', () async {
      const mockToken = 'c1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef';
      late String capturedPath;
      late Map<String, dynamic> capturedBody;

      final mockClient = MockClient((request) async {
        capturedPath = request.url.path;
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
        if (request.url.path == '/api/v1/sync/pair') {
          return http.Response(
            jsonEncode({'status': 'paired', 'auth_token': mockToken}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final client = WildcardSyncClient(
        baseUrl: 'http://10.39.230.165:8000',
        client: mockClient,
      );

      final token = await client.pair('849201');
      expect(token, mockToken);
      expect(capturedPath, '/api/v1/sync/pair');
      expect(capturedBody['pairing_code'], '849201');
      expect(capturedBody['device_id'], isNotEmpty);
      expect(capturedBody['device_name'], isNotEmpty);

      final config = await WildcardSyncClient.getOfficeConfig();
      expect(config.isPaired, isTrue);
      expect(config.authToken, mockToken);
    });

    test('WildcardSyncClient.pushUpdates sends POST /api/v1/sync/stage-incoming with X-Wildcard-Token and X-Device-ID', () async {
      const mockToken = 'push_token_64chars_abcdef1234567890abcdef1234567890abcdef12345678';
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('wildcard_auth_token', mockToken);
      await prefs.setString('wildcard_office_ip', '10.39.230.165');

      late String capturedPath;
      final capturedHeaders = <String, String>{};
      late Map<String, dynamic> capturedBody;

      final mockClient = MockClient((request) async {
        capturedPath = request.url.path;
        capturedHeaders.addAll(request.headers);
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;

        if (request.url.path == '/api/v1/sync/stage-incoming') {
          return http.Response(
            jsonEncode({'status': 'staged', 'staged_count': 1}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final client = WildcardSyncClient(
        baseUrl: 'http://10.39.230.165:8000',
        client: mockClient,
      );

      final updates = [
        {
          'item_type': 'VACCINATION_UPDATE',
          'tiger_id': 'T-11',
          'is_vaccinated': 1,
          'health_status': 'HEALTHY',
          'medical_notes': 'Administered rabies & feline distemper booster.',
        }
      ];

      final res = await client.pushUpdates(updates);
      expect(res['status'], 'success');
      expect(capturedPath, '/api/v1/sync/stage-incoming');
      expect(capturedHeaders['X-Wildcard-Token'], mockToken);
      expect(capturedHeaders['X-Device-ID'], isNotEmpty);
      expect(capturedBody['updates'], isNotEmpty);
    });

    test('WildcardSyncClient.pullMasterData sends POST /api/v1/sync/pull with token headers', () async {
      const mockToken = 'pull_token_64chars_abcdef1234567890abcdef1234567890abcdef12345678';
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('wildcard_auth_token', mockToken);
      await prefs.setString('wildcard_office_ip', '10.39.230.165');

      late String capturedPath;
      final capturedHeaders = <String, String>{};

      final mockClient = MockClient((request) async {
        capturedPath = request.url.path;
        capturedHeaders.addAll(request.headers);

        if (request.url.path == '/api/v1/sync/pull') {
          return http.Response(
            jsonEncode({
              'tigers': [],
              'biometric_profiles': [],
              'exemplar_gallery': [],
              'sightings_log': [],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final client = WildcardSyncClient(
        baseUrl: 'http://10.39.230.165:8000',
        client: mockClient,
      );

      final pullRes = await client.pullMasterData(
        includeVectors: true,
        includePhotos: false,
      );

      expect(pullRes['pulled_tigers'], 0);
      expect(capturedPath, '/api/v1/sync/pull');
      expect(capturedHeaders['X-Wildcard-Token'], mockToken);
      expect(capturedHeaders['X-Device-ID'], isNotEmpty);
    });

    test('WildcardSyncClient.executeSync accepts Map<String, bool> options and coordinates sync', () async {
      const mockToken = 'exec_token_64chars_abcdef1234567890abcdef1234567890abcdef12345678';
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('wildcard_auth_token', mockToken);
      await prefs.setString('wildcard_office_ip', '10.39.230.165');

      final calledPaths = <String>[];

      final mockClient = MockClient((request) async {
        calledPaths.add(request.url.path);
        if (request.url.path == '/api/v1/sync/stage-incoming') {
          return http.Response(
            jsonEncode({'status': 'staged'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path == '/api/v1/sync/pull') {
          return http.Response(
            jsonEncode({
              'tigers': [],
              'biometric_profiles': [],
              'exemplar_gallery': [],
              'sightings_log': [],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final client = WildcardSyncClient(
        baseUrl: 'http://10.39.230.165:8000',
        client: mockClient,
      );

      final result = await client.executeSync(
        officeIp: '10.39.230.165',
        options: {
          'push_health_updates': false,
          'push_sightings': false,
          'pull_master_profiles': true,
          'pull_gallery_photos': false,
          'pull_historical_sightings': false,
        },
      );

      expect(result.success, isTrue);
      expect(calledPaths, contains('/api/v1/sync/pull'));
    });

    test('WildcardSyncClient.testConnection returns success when server responds', () async {
      final mockClient = MockClient((request) async {
        return http.Response('{"status":"ok"}', 200);
      });

      final res = await WildcardSyncClient.testConnection(
        '192.168.1.100',
        client: mockClient,
      );

      expect(res['reachable'], isTrue);
      expect(res['statusCode'], 200);
      expect(res['message'], contains('Connected to Office PC'));
    });

    test('WildcardSyncClient.wrapNetworkError converts TimeoutException to descriptive SyncNetworkException', () {
      final err = WildcardSyncClient.wrapNetworkError(
        TimeoutException('Future not completed'),
        Uri.parse('http://192.168.42.3:8000/api/v1/sync/pair'),
      );

      expect(err, isA<SyncNetworkException>());
      expect(err.toString(), contains('Connection timed out'));
      expect(err.toString(), contains('Mobile Data'));
      expect(err.toString(), contains('192.168.42.3'));
    });
  });
}
