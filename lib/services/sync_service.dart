import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/sync_models.dart';
import 'database_service.dart';

/// Production-grade Sync Client communicating with the Central Office PC (FastAPI backend).
/// Implements cryptographic device binding, one-time pairing handshake,
/// delta push to /api/v1/sync/stage-incoming, and pull from /api/v1/sync/pull.
class WildcardSyncClient {
  static const String _keyDeviceId = 'wildcard_device_id';
  static const String _keyDeviceName = 'wildcard_device_name';
  static const String _keyOfficeIp = 'wildcard_office_ip';
  static const String _keyOfficePort = 'wildcard_office_port';
  static const String _keyAuthToken = 'wildcard_auth_token';
  static const String _keyLastSync = 'wildcard_last_sync_timestamp';

  static const String defaultDeviceName = 'RANGER-MOBILE-01';
  static const String defaultOfficeIp = '192.168.1.100';
  static const int defaultOfficePort = 8000;

  final String? baseUrl;
  final http.Client? client;

  WildcardSyncClient({this.baseUrl, this.client});

  // ── Network & URI Helpers ──

  /// Formats an IP or hostname into a clean HTTP base URI.
  static String formatBaseUrl(String officeIp, {int port = defaultOfficePort}) {
    final clean = officeIp.trim();
    if (clean.isEmpty) {
      return 'http://$defaultOfficeIp:$port';
    }
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return clean.endsWith('/') ? clean.substring(0, clean.length - 1) : clean;
    }
    if (clean.contains(':')) {
      return 'http://$clean';
    }
    return 'http://$clean:$port';
  }

  /// Converts raw network exceptions (TimeoutException, SocketException, ClientException)
  /// into an actionable SyncNetworkException with diagnostic instructions.
  static Exception wrapNetworkError(dynamic e, Uri endpoint) {
    if (e is SyncAuthException) return e;
    if (e is SyncNetworkException) return e;

    final errStr = e.toString();
    final lower = errStr.toLowerCase();

    if (e is TimeoutException ||
        lower.contains('timeout') ||
        lower.contains('future not completed')) {
      return SyncNetworkException(
        'Connection timed out after 15s trying to reach Office PC at ${endpoint.host}:${endpoint.port}.\n\n'
        'Troubleshooting Checklist:\n'
        '• Check Mobile Data: Ensure this phone is connected to Wi-Fi, not Mobile Data (LTE).\n'
        '• Same Network: Both phone and PC must be on the same Wi-Fi router or Mobile Hotspot.\n'
        '• IP Address: Confirm ${endpoint.host} matches the Office PC IP (run `ipconfig` on Windows).\n'
        '• Server Running: Verify your friend\'s FastAPI server is active on port ${endpoint.port}.\n'
        '• Windows Firewall: Ensure port ${endpoint.port} is allowed through Windows Defender Firewall.',
        endpoint: endpoint.toString(),
        originalError: e,
      );
    }

    if (e is SocketException ||
        lower.contains('socketexception') ||
        lower.contains('connection refused') ||
        lower.contains('no route to host') ||
        lower.contains('network is unreachable') ||
        lower.contains('failed host lookup')) {
      if (lower.contains('connection refused')) {
        return SyncNetworkException(
          'Connection refused by ${endpoint.host}:${endpoint.port}.\n\n'
          'The PC was reached, but no server is listening on port ${endpoint.port}. Please verify the FastAPI backend is running.',
          endpoint: endpoint.toString(),
          originalError: e,
        );
      }
      return SyncNetworkException(
        'Cannot reach Office PC at ${endpoint.host}:${endpoint.port}.\n\n'
        '• Ensure this phone has Wi-Fi enabled and is on the same local network or hotspot as the Office PC.\n'
        '• Check that the IP address (${endpoint.host}) is correct.',
        endpoint: endpoint.toString(),
        originalError: e,
      );
    }

    if (lower.contains('cleartext') || lower.contains('cleartext not permitted')) {
      return SyncNetworkException(
        'Cleartext HTTP blocked by Android policy. Ensure network security configuration permits LAN traffic.',
        endpoint: endpoint.toString(),
        originalError: e,
      );
    }

    return Exception(errStr.replaceFirst('Exception: ', ''));
  }

  /// Fast connectivity probe to verify if Office PC server is reachable before pairing/syncing.
  static Future<Map<String, dynamic>> testConnection(
    String officeIp, {
    int port = defaultOfficePort,
    http.Client? client,
    Duration timeout = const Duration(seconds: 4),
  }) async {
    final cleanIp = officeIp.trim();
    if (cleanIp.isEmpty) {
      return {
        'reachable': false,
        'message': 'Please enter a valid Office PC IP address.',
      };
    }

    final baseUri = formatBaseUrl(cleanIp, port: port);
    final probeUris = [
      Uri.parse('$baseUri/api/v1/sync/health'),
      Uri.parse('$baseUri/health'),
      Uri.parse('$baseUri/docs'),
      Uri.parse('$baseUri/'),
    ];

    final httpClient = client ?? http.Client();
    final sw = Stopwatch()..start();

    try {
      for (final uri in probeUris) {
        try {
          final res = await httpClient.get(uri).timeout(timeout);
          sw.stop();
          return {
            'reachable': true,
            'latencyMs': sw.elapsedMilliseconds,
            'statusCode': res.statusCode,
            'message': 'Connected to Office PC (${sw.elapsedMilliseconds}ms, HTTP ${res.statusCode})',
          };
        } on SocketException catch (_) {
          break; // host unreachable, don't try other paths
        } on TimeoutException catch (_) {
          break; // host timed out
        } catch (_) {
          continue;
        }
      }
      sw.stop();
      return {
        'reachable': false,
        'message': 'No response from $baseUri within ${timeout.inSeconds}s. Check Wi-Fi & IP.',
      };
    } catch (e) {
      sw.stop();
      return {
        'reachable': false,
        'message': 'Cannot reach $baseUri: ${e.toString().replaceFirst('Exception: ', '')}',
      };
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }
  }

  Future<String> _resolveBaseUri([String? overrideIp]) async {
    if (overrideIp != null && overrideIp.trim().isNotEmpty) {
      return formatBaseUrl(overrideIp);
    }
    if (baseUrl != null && baseUrl!.trim().isNotEmpty) {
      return formatBaseUrl(baseUrl!);
    }
    final config = await getOfficeConfig();
    return config.baseUri;
  }

  // ── Persistent Device Identity ──

  /// Fetches or generates a persistent RFC 4122 v4 UUID device identifier stored in shared_preferences.
  static Future<String> getOrCreateDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    var deviceId = prefs.getString(_keyDeviceId);
    if (deviceId != null && deviceId.trim().isNotEmpty) {
      return deviceId.trim();
    }

    final rnd = math.Random.secure();
    final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // RFC 4122 v4
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // Variant 1

    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    deviceId = '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20, 32)}';

    await prefs.setString(_keyDeviceId, deviceId);
    debugPrint('[WildcardSyncClient] Generated persistent Device ID: $deviceId');
    return deviceId;
  }

  /// Retrieves friendly device name (e.g. RANGER-PHONE-01).
  static Future<String> getDeviceName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyDeviceName) ?? defaultDeviceName;
  }

  /// Sets friendly device name.
  static Future<void> setDeviceName(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyDeviceName, name.trim());
  }

  /// Loads current Office PC configuration and pairing state.
  static Future<OfficeConfig> getOfficeConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final deviceId = await getOrCreateDeviceId();
    final deviceName = prefs.getString(_keyDeviceName) ?? defaultDeviceName;
    final officeIp = prefs.getString(_keyOfficeIp) ?? defaultOfficeIp;
    final officePort = prefs.getInt(_keyOfficePort) ?? defaultOfficePort;
    final authToken = prefs.getString(_keyAuthToken);
    final lastSyncRaw = prefs.getString(_keyLastSync);

    return OfficeConfig(
      officeIp: officeIp,
      officePort: officePort,
      deviceId: deviceId,
      deviceName: deviceName,
      authToken: authToken,
      lastSyncTime: lastSyncRaw != null ? DateTime.tryParse(lastSyncRaw) : null,
    );
  }

  /// Persists Office PC network details.
  static Future<void> saveOfficeNetworkConfig({
    required String officeIp,
    int port = defaultOfficePort,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyOfficeIp, officeIp.trim());
    await prefs.setInt(_keyOfficePort, port);
  }

  /// Revokes local pairing and deletes stored authentication token.
  static Future<void> unpair() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyAuthToken);
    debugPrint('[WildcardSyncClient] Device unpaired; auth token cleared.');
  }

  // ── Cryptographic Pairing Handshake ──

  /// Instance method to pair using configured base URL or provided office IP.
  Future<String> pair(
    String pairingCode, {
    String? officeIp,
    int port = defaultOfficePort,
  }) async {
    final targetIp = officeIp ?? baseUrl ?? (await getOfficeConfig()).officeIp;
    return pairWithOffice(targetIp, pairingCode, port: port, client: client);
  }

  /// Sends POST /api/v1/sync/pair with device_id, device_name, and pairing_code.
  /// On success, securely saves the returned 64-character hex auth_token to local storage.
  static Future<String> pairWithOffice(
    String officeIp,
    String pairingCode, {
    int port = defaultOfficePort,
    http.Client? client,
  }) async {
    final cleanIp = officeIp.trim();
    final cleanCode = pairingCode.trim();

    if (cleanIp.isEmpty) {
      throw ArgumentError('Office PC IP address cannot be empty.');
    }
    if (cleanCode.isEmpty) {
      throw ArgumentError('Pairing code cannot be empty.');
    }

    final deviceId = await getOrCreateDeviceId();
    final deviceName = await getDeviceName();
    final baseUri = formatBaseUrl(cleanIp, port: port);
    final uri = Uri.parse('$baseUri/api/v1/sync/pair');

    final payload = jsonEncode({
      'device_id': deviceId,
      'device_name': deviceName,
      'pairing_code': cleanCode,
    });

    final httpClient = client ?? http.Client();
    try {
      debugPrint('[WildcardSyncClient] Initiating pairing request to $uri...');
      final response = await httpClient
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: payload,
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final authToken = (data['auth_token'] as String?)?.trim();

        if (authToken == null || authToken.isEmpty) {
          throw const FormatException(
            'Server response missing valid auth_token.',
          );
        }

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_keyAuthToken, authToken);
        await prefs.setString(_keyOfficeIp, cleanIp);
        await prefs.setInt(_keyOfficePort, port);

        debugPrint(
          '[WildcardSyncClient] Pairing successful! Whitelisted auth_token acquired '
          '(length=${authToken.length}).',
        );
        return authToken;
      } else if (response.statusCode == 403 || response.statusCode == 401) {
        throw SyncAuthException(
          'Pairing rejected by server: Invalid or expired pairing code.',
          statusCode: response.statusCode,
        );
      } else {
        String detail = 'HTTP ${response.statusCode}';
        try {
          final errBody = jsonDecode(response.body);
          if (errBody is Map && errBody['detail'] != null) {
            detail = errBody['detail'].toString();
          }
        } catch (_) {}
        throw Exception('Pairing failed: $detail');
      }
    } catch (e) {
      throw wrapNetworkError(e, uri);
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }
  }

  // ── Local Database SQLite Query Helpers ──

  /// Queries live SQLite tables where sync_status = 'LOCAL' and formats them into
  /// the staged updates payload expected by the server.
  static Future<List<Map<String, dynamic>>> collectLocalUpdates({
    bool includeVaccinationAndHealth = true,
    bool includeSightings = true,
    String? sinceTimestamp,
  }) async {
    final updates = <Map<String, dynamic>>[];

    // 1. Vaccination & Health Updates from tigers table
    if (includeVaccinationAndHealth) {
      final modifiedTigers = await DatabaseService.getModifiedTigersForSync(
        sinceTimestamp: sinceTimestamp,
      );
      for (final tiger in modifiedTigers) {
        final tigerId = tiger['tiger_id']?.toString() ?? '';
        if (tigerId.isEmpty) continue;

        final bool isVax = tiger['is_vaccinated'] == 1 ||
            tiger['is_vaccinated'] == true ||
            tiger['is_vaccinated'] == '1';

        final item = <String, dynamic>{
          'item_type': 'VACCINATION_UPDATE',
          'tiger_id': tigerId,
          'payload_json': jsonEncode({
            'tiger_id': tigerId,
            'common_name': tiger['common_name'],
            'is_vaccinated': isVax ? 1 : 0,
            'health_status': tiger['health_status'] ?? 'HEALTHY',
            'medical_notes': tiger['medical_notes'] ?? '',
            'notes': tiger['notes'] ?? '',
            'updated_at': tiger['updated_at'] ?? DateTime.now().toIso8601String(),
          }),
          'payload': {
            'tiger_id': tigerId,
            'common_name': tiger['common_name'],
            'is_vaccinated': isVax ? 1 : 0,
            'health_status': tiger['health_status'] ?? 'HEALTHY',
            'medical_notes': tiger['medical_notes'] ?? '',
            'notes': tiger['notes'] ?? '',
          },
          'is_vaccinated': isVax ? 1 : 0,
          'health_status': tiger['health_status'] ?? 'HEALTHY',
          'medical_notes': tiger['medical_notes'] ?? '',
        };
        updates.add(item);
      }
    }

    // 2. Local sightings from sightings_log table
    if (includeSightings) {
      final unsynced = await DatabaseService.getUnsyncedSightings();
      for (final s in unsynced) {
        final sightingMap = Map<String, dynamic>.from(s);
        final item = <String, dynamic>{
          'item_type': 'FIELD_SIGHTING',
          'tiger_id': s['tiger_id']?.toString(),
          'payload_json': jsonEncode(sightingMap),
          'payload': sightingMap,
          ...sightingMap,
        };
        updates.add(item);
      }
    }

    return updates;
  }

  // ── Push Method (POST /api/v1/sync/stage-incoming) ──

  /// Sends local field updates to the office PC staging inbox.
  /// Authenticates using headers: X-Wildcard-Token and X-Device-Id (and X-Device-ID).
  Future<Map<String, dynamic>> pushUpdates(
    List<Map<String, dynamic>> updates, {
    String? officeIp,
  }) async {
    final config = await getOfficeConfig();
    if (!config.isPaired || config.authToken == null) {
      throw const SyncAuthException(
        'Device is not paired with the Office PC. Please enter the pairing code first.',
      );
    }

    if (updates.isEmpty) {
      return {'pushed_count': 0, 'status': 'no_updates'};
    }

    final baseUri = await _resolveBaseUri(officeIp);
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'X-Wildcard-Token': config.authToken!,
      'X-Device-ID': config.deviceId,
    };

    final stageUri = Uri.parse('$baseUri/api/v1/sync/stage-incoming');
    final httpClient = client ?? http.Client();

    try {
      debugPrint('[WildcardSyncClient] Pushing ${updates.length} updates to $stageUri...');

      // First attempt: Wrapped dictionary body { "device_id": ..., "updates": [...] }
      final dictBody = jsonEncode({
        'device_id': config.deviceId,
        'device_name': config.deviceName,
        'timestamp': DateTime.now().toIso8601String(),
        'updates': updates,
        'items': updates,
      });

      var response = await httpClient
          .post(stageUri, headers: headers, body: dictBody)
          .timeout(const Duration(seconds: 30));

      // Handle 403 / 401 Revocation
      if (response.statusCode == 403 || response.statusCode == 401) {
        await unpair();
        throw const SyncAuthException(
          'Authentication revoked: The Office PC has invalidated or revoked this device token. Please re-pair.',
          statusCode: 403,
        );
      }

      // If server expected direct JSON array (FastAPI List[UpdateModel])
      if (response.statusCode == 422) {
        debugPrint('[WildcardSyncClient] Retrying push with direct list payload...');
        final listBody = jsonEncode(updates);
        response = await httpClient
            .post(stageUri, headers: headers, body: listBody)
            .timeout(const Duration(seconds: 30));

        if (response.statusCode == 403 || response.statusCode == 401) {
          await unpair();
          throw const SyncAuthException(
            'Authentication revoked: The Office PC has invalidated or revoked this device token. Please re-pair.',
            statusCode: 403,
          );
        }
      }

      // If /api/v1/sync/stage-incoming is 404, fallback to /api/v1/sync/push
      if (response.statusCode == 404) {
        debugPrint('[WildcardSyncClient] /stage-incoming 404; falling back to /push endpoint...');
        final pushUri = Uri.parse('$baseUri/api/v1/sync/push');
        final sightings = updates
            .where((u) => u['item_type'] == 'FIELD_SIGHTING')
            .map((u) => u['payload'] is Map ? u['payload'] : u)
            .toList();
        final health = updates
            .where((u) => u['item_type'] != 'FIELD_SIGHTING')
            .map((u) => u['payload'] is Map ? u['payload'] : u)
            .toList();

        final legacyBody = jsonEncode({
          'device_id': config.deviceId,
          'device_name': config.deviceName,
          'timestamp': DateTime.now().toIso8601String(),
          'sightings': sightings,
          'health_updates': health,
        });

        response = await httpClient
            .post(pushUri, headers: headers, body: legacyBody)
            .timeout(const Duration(seconds: 30));
      }

      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception(
          'Push failed: HTTP ${response.statusCode} - ${response.body}',
        );
      }

      // Successful push: Mark local SQLite records as SYNCED_DESKTOP
      final pushedSightingIds = <int>[];
      final pushedTigerIds = <String>[];

      for (final u in updates) {
        if (u['item_type'] == 'FIELD_SIGHTING') {
          final sid = u['sighting_id'] ?? (u['payload'] is Map ? u['payload']['sighting_id'] : null);
          if (sid is int) pushedSightingIds.add(sid);
        } else {
          final tid = u['tiger_id']?.toString();
          if (tid != null && tid.isNotEmpty) pushedTigerIds.add(tid);
        }
      }

      if (pushedSightingIds.isNotEmpty) {
        await DatabaseService.markSightingsAsSynced(pushedSightingIds);
      }
      if (pushedTigerIds.isNotEmpty) {
        await DatabaseService.markTigersAsSynced(pushedTigerIds);
      }

      debugPrint(
        '[WildcardSyncClient] Successfully staged ${updates.length} updates '
        '(${pushedSightingIds.length} sightings, ${pushedTigerIds.length} tigers).',
      );

      return {
        'status': 'success',
        'pushed_count': updates.length,
        'pushed_sightings': pushedSightingIds.length,
        'pushed_health_updates': pushedTigerIds.length,
      };
    } catch (e) {
      throw wrapNetworkError(e, stageUri);
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }
  }

  // ── Pull Method (POST /api/v1/sync/pull) ──

  /// Pulls master tiger profiles, 512-D canonical embeddings, and exemplar photos.
  /// Automatically upserts records into local SQLite and downloads images for offline view.
  Future<Map<String, dynamic>> pullMasterData({
    String? officeIp,
    bool includeVectors = true,
    bool includePhotos = true,
    bool includeSightings = false,
    String? lastSyncTimestamp,
    void Function(String phase, double progress)? onProgress,
  }) async {
    final config = await getOfficeConfig();
    if (!config.isPaired || config.authToken == null) {
      throw const SyncAuthException(
        'Device is not paired with the Office PC. Please enter the pairing code first.',
      );
    }

    final baseUri = await _resolveBaseUri(officeIp);
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'X-Wildcard-Token': config.authToken!,
      'X-Device-ID': config.deviceId,
    };

    final pullUri = Uri.parse('$baseUri/api/v1/sync/pull');
    final pullBody = jsonEncode({
      'device_id': config.deviceId,
      'include_master_vectors': includeVectors,
      'include_gallery_photos': includePhotos,
      'include_historical_sightings': includeSightings,
      'last_sync_timestamp': lastSyncTimestamp ?? config.lastSyncTime?.toIso8601String(),
    });

    final httpClient = client ?? http.Client();
    try {
      onProgress?.call('Requesting master data from Office PC...', 0.50);
      debugPrint('[WildcardSyncClient] Requesting pull from $pullUri...');

      final response = await httpClient
          .post(pullUri, headers: headers, body: pullBody)
          .timeout(const Duration(seconds: 45));

      if (response.statusCode == 403 || response.statusCode == 401) {
        await unpair();
        throw const SyncAuthException(
          'Authentication revoked: The Office PC has invalidated or revoked this device token. Please re-pair.',
          statusCode: 403,
        );
      }

      if (response.statusCode != 200) {
        throw Exception(
          'Pull failed: HTTP ${response.statusCode} - ${response.body}',
        );
      }

      final pullData = jsonDecode(response.body) as Map<String, dynamic>;

      onProgress?.call('Upserting master data into local SQLite database...', 0.70);

      final rawTigers = (pullData['tigers'] as List?)
          ?.map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      final rawProfiles = (pullData['biometric_profiles'] as List?)
          ?.map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      final rawExemplars = (pullData['exemplar_gallery'] as List?)
          ?.map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      final rawSightings = (pullData['sightings_log'] as List?)
          ?.map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

      final hasData = (rawTigers != null && rawTigers.isNotEmpty) ||
          (rawProfiles != null && rawProfiles.isNotEmpty) ||
          (rawExemplars != null && rawExemplars.isNotEmpty) ||
          (rawSightings != null && rawSightings.isNotEmpty);

      final upsertMetrics = hasData
          ? await DatabaseService.upsertSyncPullData(
              tigers: rawTigers,
              biometricProfiles: rawProfiles,
              exemplarGallery: rawExemplars,
              sightingsLog: rawSightings,
            )
          : const <String, int>{
              'tigers': 0,
              'profiles': 0,
              'exemplars': 0,
              'sightings': 0,
            };

      var downloadedImages = 0;

      // Download exemplar photos into device local documents directory
      if (includePhotos && rawExemplars != null && rawExemplars.isNotEmpty) {
        onProgress?.call('Downloading multi-angle reference photos...', 0.85);

        final docsDir = await getApplicationDocumentsDirectory();
        final exemplarsDir = Directory(join(docsDir.path, 'tiger_exemplars'));
        if (!await exemplarsDir.exists()) {
          await exemplarsDir.create(recursive: true);
        }

        for (final eg in rawExemplars) {
          final exemplarId = eg['exemplar_id'] as int?;
          final remoteUrl = (eg['image_url'] as String?)?.trim() ??
              (eg['image_path'] as String?)?.trim() ??
              '';

          if (remoteUrl.startsWith('http://') ||
              remoteUrl.startsWith('https://') ||
              remoteUrl.startsWith('/api/v1/')) {
            try {
              final fullUri = remoteUrl.startsWith('http')
                  ? Uri.parse(remoteUrl)
                  : Uri.parse('$baseUri$remoteUrl');

              final imgRes = await httpClient
                  .get(fullUri, headers: headers)
                  .timeout(const Duration(seconds: 15));

              if (imgRes.statusCode == 200 && imgRes.bodyBytes.isNotEmpty) {
                final filename = basename(fullUri.path);
                final localFile = File(join(exemplarsDir.path, filename));
                await localFile.writeAsBytes(imgRes.bodyBytes, flush: true);

                if (exemplarId != null && exemplarId > 0) {
                  await DatabaseService.updateExemplarLocalPath(
                    exemplarId,
                    localFile.path,
                  );
                }
                downloadedImages++;
              }
            } catch (e) {
              debugPrint('[WildcardSyncClient] Failed to download exemplar $remoteUrl: $e');
            }
          }
        }
      }

      return {
        'pulled_tigers': upsertMetrics['tigers'] ?? 0,
        'pulled_profiles': upsertMetrics['profiles'] ?? 0,
        'pulled_exemplars': upsertMetrics['exemplars'] ?? 0,
        'pulled_sightings': upsertMetrics['sightings'] ?? 0,
        'downloaded_images': downloadedImages,
      };
    } catch (e) {
      throw wrapNetworkError(e, pullUri);
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }
  }

  // ── Delta Push & Pull Orchestration ──

  /// Executes delta synchronization according to the ranger's selected options.
  /// Accepts either `Map<String, bool>` or [SyncOptions] object.
  Future<SyncResult> executeSync({
    String? officeIp,
    Map<String, bool>? options,
    SyncOptions? syncOptions,
    void Function(String phase, double progress)? onProgress,
  }) async {
    final startTime = DateTime.now();

    // Resolve options
    final bool pushHealth = syncOptions?.pushHealthUpdates ??
        options?['push_health_updates'] ??
        options?['pushHealthUpdates'] ??
        options?['push_health'] ??
        true;

    final bool pushSightings = syncOptions?.pushSightings ??
        options?['push_sightings'] ??
        options?['pushSightings'] ??
        true;

    final bool pullProfiles = syncOptions?.pullMasterProfiles ??
        options?['pull_master_profiles'] ??
        options?['pullMasterProfiles'] ??
        options?['pull_vectors'] ??
        true;

    final bool pullPhotos = syncOptions?.pullGalleryPhotos ??
        options?['pull_gallery_photos'] ??
        options?['pullGalleryPhotos'] ??
        options?['pull_photos'] ??
        true;

    final bool pullHistory = syncOptions?.pullHistoricalSightings ??
        options?['pull_historical_sightings'] ??
        options?['pullHistoricalSightings'] ??
        false;

    try {
      final config = await getOfficeConfig();
      if (!config.isPaired || config.authToken == null) {
        throw const SyncAuthException(
          'Device is not paired with the Office PC. Please enter the pairing code first.',
        );
      }

      var pushedSightings = 0;
      var pushedHealth = 0;
      var pulledTigers = 0;
      var pulledProfilesCount = 0;
      var pulledExemplarsCount = 0;
      var pulledSightingsCount = 0;
      var downloadedImagesCount = 0;

      // ── Phase 1: Push Local Field Updates ──
      if (pushHealth || pushSightings) {
        onProgress?.call('Querying local tables for un-synced field updates...', 0.15);

        final updates = await collectLocalUpdates(
          includeVaccinationAndHealth: pushHealth,
          includeSightings: pushSightings,
          sinceTimestamp: config.lastSyncTime?.toIso8601String(),
        );

        if (updates.isNotEmpty) {
          onProgress?.call('Pushing ${updates.length} updates to Central Staging...', 0.30);
          final pushRes = await pushUpdates(updates, officeIp: officeIp);
          pushedSightings = (pushRes['pushed_sightings'] as int?) ?? 0;
          pushedHealth = (pushRes['pushed_health_updates'] as int?) ?? 0;
        }
      }

      // ── Phase 2: Pull Master Updates ──
      if (pullProfiles || pullPhotos || pullHistory) {
        final pullRes = await pullMasterData(
          officeIp: officeIp,
          includeVectors: pullProfiles,
          includePhotos: pullPhotos,
          includeSightings: pullHistory,
          lastSyncTimestamp: config.lastSyncTime?.toIso8601String(),
          onProgress: onProgress,
        );

        pulledTigers = (pullRes['pulled_tigers'] as int?) ?? 0;
        pulledProfilesCount = (pullRes['pulled_profiles'] as int?) ?? 0;
        pulledExemplarsCount = (pullRes['pulled_exemplars'] as int?) ?? 0;
        pulledSightingsCount = (pullRes['pulled_sightings'] as int?) ?? 0;
        downloadedImagesCount = (pullRes['downloaded_images'] as int?) ?? 0;
      }

      // Record successful sync timestamp
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyLastSync, DateTime.now().toIso8601String());

      onProgress?.call('Sync completed successfully!', 1.0);

      return SyncResult(
        success: true,
        pushedSightingsCount: pushedSightings,
        pushedHealthUpdatesCount: pushedHealth,
        pulledTigersCount: pulledTigers,
        pulledProfilesCount: pulledProfilesCount,
        pulledExemplarsCount: pulledExemplarsCount,
        pulledSightingsCount: pulledSightingsCount,
        downloadedImagesCount: downloadedImagesCount,
        timestamp: startTime,
      );
    } on SyncAuthException {
      rethrow;
    } on SocketException catch (e) {
      final config = await getOfficeConfig();
      return SyncResult.failure(
        'Cannot connect to Office PC at ${config.officeIp}:${config.officePort}. '
        'Ensure you are connected to the office Wi-Fi / LAN hotspot (${e.message}).',
      );
    } catch (e) {
      debugPrint('[WildcardSyncClient] Sync execution error: $e');
      return SyncResult.failure(e.toString());
    }
  }
}

/// Backward-compatible static wrapper for existing code and tests.
class SyncService {
  static const String defaultDeviceName = WildcardSyncClient.defaultDeviceName;
  static const String defaultOfficeIp = WildcardSyncClient.defaultOfficeIp;
  static const int defaultOfficePort = WildcardSyncClient.defaultOfficePort;

  static Future<String> getOrCreateDeviceId() =>
      WildcardSyncClient.getOrCreateDeviceId();

  static Future<String> getDeviceName() => WildcardSyncClient.getDeviceName();

  static Future<void> setDeviceName(String name) =>
      WildcardSyncClient.setDeviceName(name);

  static Future<OfficeConfig> getOfficeConfig() =>
      WildcardSyncClient.getOfficeConfig();

  static Future<void> saveOfficeNetworkConfig({
    required String officeIp,
    int port = defaultOfficePort,
  }) =>
      WildcardSyncClient.saveOfficeNetworkConfig(
        officeIp: officeIp,
        port: port,
      );

  static Future<void> unpair() => WildcardSyncClient.unpair();

  static Future<String> pairWithOffice(
    String officeIp,
    String pairingCode, {
    int port = defaultOfficePort,
    http.Client? client,
  }) =>
      WildcardSyncClient.pairWithOffice(
        officeIp,
        pairingCode,
        port: port,
        client: client,
      );

  static Future<SyncResult> executeSync(
    SyncOptions options, {
    http.Client? client,
    void Function(String phase, double progress)? onProgress,
  }) =>
      WildcardSyncClient(client: client).executeSync(
        syncOptions: options,
        onProgress: onProgress,
      );

  static Future<Map<String, dynamic>> testConnection(
    String officeIp, {
    int port = defaultOfficePort,
    http.Client? client,
  }) =>
      WildcardSyncClient.testConnection(
        officeIp,
        port: port,
        client: client,
      );
}
