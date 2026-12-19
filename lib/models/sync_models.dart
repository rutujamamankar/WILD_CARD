/// Data models for local Wi-Fi / LAN synchronization with the Office PC backend.
class SyncOptions {
  final bool pushHealthUpdates;
  final bool pushSightings;
  final bool pullMasterProfiles;
  final bool pullGalleryPhotos;
  final bool pullHistoricalSightings;

  const SyncOptions({
    this.pushHealthUpdates = true,
    this.pushSightings = true,
    this.pullMasterProfiles = true,
    this.pullGalleryPhotos = true,
    this.pullHistoricalSightings = false,
  });

  SyncOptions copyWith({
    bool? pushHealthUpdates,
    bool? pushSightings,
    bool? pullMasterProfiles,
    bool? pullGalleryPhotos,
    bool? pullHistoricalSightings,
  }) {
    return SyncOptions(
      pushHealthUpdates: pushHealthUpdates ?? this.pushHealthUpdates,
      pushSightings: pushSightings ?? this.pushSightings,
      pullMasterProfiles: pullMasterProfiles ?? this.pullMasterProfiles,
      pullGalleryPhotos: pullGalleryPhotos ?? this.pullGalleryPhotos,
      pullHistoricalSightings:
          pullHistoricalSightings ?? this.pullHistoricalSightings,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'push_health_updates': pushHealthUpdates,
      'push_sightings': pushSightings,
      'pull_master_profiles': pullMasterProfiles,
      'pull_gallery_photos': pullGalleryPhotos,
      'pull_historical_sightings': pullHistoricalSightings,
    };
  }

  factory SyncOptions.fromJson(Map<String, dynamic> json) {
    return SyncOptions(
      pushHealthUpdates: json['push_health_updates'] as bool? ?? true,
      pushSightings: json['push_sightings'] as bool? ?? true,
      pullMasterProfiles: json['pull_master_profiles'] as bool? ?? true,
      pullGalleryPhotos: json['pull_gallery_photos'] as bool? ?? true,
      pullHistoricalSightings:
          json['pull_historical_sightings'] as bool? ?? false,
    );
  }
}

/// Connection, identity, and token configuration for communicating with the Office PC.
class OfficeConfig {
  final String officeIp;
  final int officePort;
  final String deviceId;
  final String deviceName;
  final String? authToken;
  final DateTime? lastSyncTime;

  const OfficeConfig({
    required this.officeIp,
    this.officePort = 8000,
    required this.deviceId,
    this.deviceName = 'RANGER-MOBILE-01',
    this.authToken,
    this.lastSyncTime,
  });

  bool get isPaired => authToken != null && authToken!.trim().isNotEmpty;

  String get baseUri {
    final cleanIp = officeIp.trim();
    if (cleanIp.startsWith('http://') || cleanIp.startsWith('https://')) {
      return cleanIp.endsWith('/')
          ? cleanIp.substring(0, cleanIp.length - 1)
          : cleanIp;
    }
    return 'http://$cleanIp:$officePort';
  }

  OfficeConfig copyWith({
    String? officeIp,
    int? officePort,
    String? deviceId,
    String? deviceName,
    String? authToken,
    DateTime? lastSyncTime,
    bool clearToken = false,
  }) {
    return OfficeConfig(
      officeIp: officeIp ?? this.officeIp,
      officePort: officePort ?? this.officePort,
      deviceId: deviceId ?? this.deviceId,
      deviceName: deviceName ?? this.deviceName,
      authToken: clearToken ? null : (authToken ?? this.authToken),
      lastSyncTime: lastSyncTime ?? this.lastSyncTime,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'office_ip': officeIp,
      'office_port': officePort,
      'device_id': deviceId,
      'device_name': deviceName,
      'auth_token': authToken,
      'last_sync_time': lastSyncTime?.toIso8601String(),
    };
  }

  factory OfficeConfig.fromJson(Map<String, dynamic> json) {
    return OfficeConfig(
      officeIp: json['office_ip'] as String? ?? '192.168.1.100',
      officePort: json['office_port'] as int? ?? 8000,
      deviceId: json['device_id'] as String? ?? '',
      deviceName: json['device_name'] as String? ?? 'RANGER-MOBILE-01',
      authToken: json['auth_token'] as String?,
      lastSyncTime: json['last_sync_time'] != null
          ? DateTime.tryParse(json['last_sync_time'] as String)
          : null,
    );
  }
}

/// Detailed outcome metrics for a completed or failed delta synchronization run.
class SyncResult {
  final bool success;
  final int pushedSightingsCount;
  final int pushedHealthUpdatesCount;
  final int pulledTigersCount;
  final int pulledProfilesCount;
  final int pulledExemplarsCount;
  final int pulledSightingsCount;
  final int downloadedImagesCount;
  final String? errorMessage;
  final DateTime timestamp;

  const SyncResult({
    required this.success,
    this.pushedSightingsCount = 0,
    this.pushedHealthUpdatesCount = 0,
    this.pulledTigersCount = 0,
    this.pulledProfilesCount = 0,
    this.pulledExemplarsCount = 0,
    this.pulledSightingsCount = 0,
    this.downloadedImagesCount = 0,
    this.errorMessage,
    required this.timestamp,
  });

  factory SyncResult.failure(String error) {
    return SyncResult(
      success: false,
      errorMessage: error,
      timestamp: DateTime.now(),
    );
  }

  String summary() {
    if (!success) {
      return 'Sync Failed: ${errorMessage ?? "Unknown error"}';
    }
    final parts = <String>[];
    if (pushedSightingsCount > 0) parts.add('$pushedSightingsCount sightings pushed');
    if (pushedHealthUpdatesCount > 0) parts.add('$pushedHealthUpdatesCount tiger updates pushed');
    if (pulledTigersCount > 0) parts.add('$pulledTigersCount tigers pulled');
    if (pulledProfilesCount > 0) parts.add('$pulledProfilesCount Re-ID profiles pulled');
    if (pulledExemplarsCount > 0) parts.add('$pulledExemplarsCount reference photos registered');
    if (downloadedImagesCount > 0) parts.add('$downloadedImagesCount images downloaded');
    if (pulledSightingsCount > 0) parts.add('$pulledSightingsCount historical sightings pulled');
    if (parts.isEmpty) {
      return 'Sync Complete: All data was already up to date.';
    }
    return 'Sync Complete: ${parts.join(', ')}.';
  }
}

/// Exception thrown when cryptographic authentication or token validation fails against the Office PC.
class SyncAuthException implements Exception {
  final String message;
  final int statusCode;

  const SyncAuthException(
    this.message, {
    this.statusCode = 403,
  });

  @override
  String toString() => 'SyncAuthException: $message (HTTP $statusCode)';
}

/// Exception thrown when local Wi-Fi, LAN, or network connectivity fails against the Office PC.
class SyncNetworkException implements Exception {
  final String message;
  final String? endpoint;
  final dynamic originalError;

  const SyncNetworkException(
    this.message, {
    this.endpoint,
    this.originalError,
  });

  @override
  String toString() => message;
}
