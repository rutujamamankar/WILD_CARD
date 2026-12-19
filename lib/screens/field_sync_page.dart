import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/sync_models.dart';
import '../services/database_service.dart';
import '../services/sync_service.dart';
import 'dashboard_screen.dart';

class FieldSyncPage extends StatefulWidget {
  const FieldSyncPage({super.key});

  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static Future<void> reloadRecords() async {
    revision.value++;
  }

  @override
  State<FieldSyncPage> createState() => _FieldSyncPageState();
}

class _FieldSyncPageState extends State<FieldSyncPage> {
  static const Color white = Color(0xFFFFFFFF);
  static const Color deepGreen = Color(0xFF162A20);
  static const Color gold = Color(0xFFE2B653);
  static const Color goldLight = Color(0xFFF9DFA5);
  static const Color mutedGrey = Color(0xFFA3A39B);

  // Queue State
  bool _isLoading = true;
  String? _loadError;
  List<Map<String, dynamic>> _queue = [];
  Map<String, int> _pendingCounts = {'sightings': 0, 'tigers': 0, 'total': 0};

  // Connection & Pairing State
  late final TextEditingController _ipController;
  late final TextEditingController _pairingCodeController;
  OfficeConfig? _officeConfig;
  bool _isPairing = false;
  String? _pairingError;

  // Selective Checkboxes State
  bool _pushHealthUpdates = true;
  bool _pushSightings = true;
  bool _pullMasterProfiles = true;
  bool _pullGalleryPhotos = true;
  bool _pullHistoricalSightings = false;

  // Sync Progress State
  bool _isSyncing = false;
  String? _syncPhase;
  double _syncProgress = 0.0;
  SyncResult? _lastSyncResult;

  // Connection Test State
  bool _isTestingConnection = false;
  String? _connectionTestResult;
  bool? _isConnectionSuccess;

  String _tr(String en, String mr) => DashboardScreen.tr(en, mr);

  @override
  void initState() {
    super.initState();
    _ipController = TextEditingController(text: SyncService.defaultOfficeIp);
    _pairingCodeController = TextEditingController();

    FieldSyncPage.revision.addListener(_handleRevision);
    DatabaseService.sightingsRevision.addListener(_handleRevision);

    _loadInitialState();
  }

  void _handleRevision() {
    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadRecords();
      });
    }
  }

  @override
  void dispose() {
    _ipController.dispose();
    _pairingCodeController.dispose();
    FieldSyncPage.revision.removeListener(_handleRevision);
    DatabaseService.sightingsRevision.removeListener(_handleRevision);
    super.dispose();
  }

  Future<void> _loadInitialState() async {
    await _loadConfig();
    await _loadRecords();
  }

  Future<void> _loadConfig() async {
    try {
      final config = await SyncService.getOfficeConfig();
      if (!mounted) return;
      setState(() {
        _officeConfig = config;
        if (_ipController.text.trim() != config.officeIp.trim()) {
          _ipController.text = config.officeIp;
        }
      });
    } catch (e) {
      debugPrint('[FieldSync] Failed to load OfficeConfig: $e');
    }
  }

  Future<void> _loadRecords() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final sightings = await DatabaseService.getLocalSyncQueue();
      final queue = sightings.map((sighting) {
        final tigerId = sighting['tiger_id']?.toString();
        final hasVerifiedIdentity =
            (sighting['verified_flag'] == 1 || sighting['verified_flag'] == true) &&
            tigerId != null &&
            sighting['common_name'] != null;
        final status = hasVerifiedIdentity
            ? 'Confirmed'
            : tigerId == null
                ? 'Unidentified'
                : 'Needs review';
        final zone = sighting['range_zone']?.toString().toUpperCase();
        final rawTime = sighting['sighting_timestamp']?.toString() ?? '';
        final cleanTime = rawTime.replaceFirst('T', ' ').split('.').first;
        final syncStatus = sighting['sync_status']?.toString().toUpperCase() ?? 'LOCAL';

        return {
          'id': hasVerifiedIdentity ? tigerId : (sighting['suggested_tiger_id'] != null ? 'SUGG' : 'UNK'),
          'name': hasVerifiedIdentity
              ? sighting['common_name'].toString()
              : (sighting['suggested_tiger_id'] != null
                  ? 'Suggested: ${sighting['suggested_tiger_id']}'
                  : 'Unidentified tiger'),
          'location': sighting['sub_range']?.toString() ??
              sighting['station_id']?.toString() ??
              'Unknown location',
          'zone': zone == 'CORE'
              ? 'Core zone'
              : zone == 'BUFFER'
                  ? 'Buffer zone'
                  : 'Unknown zone',
          'recordId': 'S-${sighting['sighting_id']}',
          'sightingId': sighting['sighting_id'],
          'time': cleanTime,
          'status': status,
          'syncStatus': syncStatus,
        };
      }).toList();

      final pendingCounts = await DatabaseService.getPendingSyncCounts();

      if (!mounted) return;
      setState(() {
        _queue = queue;
        _pendingCounts = pendingCounts;
        _isLoading = false;
        _loadError = null;
      });
    } catch (error) {
      debugPrint('[FieldSync] Failed to load local queue: $error');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = error.toString();
      });
    }
  }

  Future<void> _saveIpAddress() async {
    final ip = _ipController.text.trim();
    if (ip.isEmpty) return;
    await SyncService.saveOfficeNetworkConfig(officeIp: ip);
    await _loadConfig();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: deepGreen,
        content: Text(_tr('Office IP saved: $ip', 'ऑफिस आयपी सेव्ह केले: $ip')),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _testConnection() async {
    final ip = _ipController.text.trim();
    if (ip.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.orange.shade900,
          content: Text(_tr('Please enter an Office PC IP first.', 'कृपया प्रथम ऑफिस पीसी आयपी टाका.')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _isTestingConnection = true;
      _connectionTestResult = null;
      _isConnectionSuccess = null;
    });

    try {
      final res = await SyncService.testConnection(ip);
      if (!mounted) return;
      setState(() {
        _isTestingConnection = false;
        _isConnectionSuccess = res['reachable'] as bool? ?? false;
        _connectionTestResult = res['message'] as String?;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isTestingConnection = false;
        _isConnectionSuccess = false;
        _connectionTestResult = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _pairDevice() async {
    final ip = _ipController.text.trim();
    final code = _pairingCodeController.text.trim();
    if (ip.isEmpty || code.isEmpty) {
      setState(() {
        _pairingError = _tr(
          'Please enter both Office IP and Pairing Code.',
          'कृपया ऑफिस आयपी आणि पेअरिंग कोड दोन्ही प्रविष्ट करा.',
        );
      });
      return;
    }

    setState(() {
      _isPairing = true;
      _pairingError = null;
    });

    try {
      final client = WildcardSyncClient(baseUrl: ip);
      await client.pair(code);
      _pairingCodeController.clear();
      await _loadConfig();
      await _loadRecords();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.green.shade800,
          content: Text(
            _tr(
              'Device paired successfully with Office PC!',
              'डिव्हाइस ऑफिस पीसी सोबत यशस्वीरित्या पेअर केले!',
            ),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _pairingError = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _isPairing = false);
      }
    }
  }

  Future<void> _unpairDevice() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: deepGreen,
        title: Text(
          _tr('Unpair Device?', 'डिव्हाइस अनपेअर करायचे?'),
          style: const TextStyle(color: goldLight, fontWeight: FontWeight.bold),
        ),
        content: Text(
          _tr(
            'This will clear the cryptographic auth token. You will need a new pairing code from the Office PC to sync again.',
            'यामुळे ऑथ टोकन हटवले जाईल. पुन्हा सिंक करण्यासाठी तुम्हाला ऑफिस पीसीकडून नवीन पेअरिंग कोड लागेल.',
          ),
          style: const TextStyle(color: white),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_tr('CANCEL', 'रद्द करा'), style: const TextStyle(color: mutedGrey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_tr('UNPAIR', 'अनपेअर करा'), style: const TextStyle(color: white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await SyncService.unpair();
      await _loadConfig();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: deepGreen,
          content: Text(_tr('Device has been unpaired.', 'डिव्हाइस अनपेअर केले आहे.')),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _triggerSync() async {
    if (_officeConfig == null || !_officeConfig!.isPaired) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.orange.shade900,
          content: Text(
            _tr(
              'Device must be paired with Office PC before syncing.',
              'सिंक करण्यापूर्वी डिव्हाइस ऑफिस पीसी सोबत पेअर केलेले असणे आवश्यक आहे.',
            ),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _isSyncing = true;
      _syncPhase = _tr('Connecting to Office PC...', 'ऑफिस पीसीशी जोडत आहे...');
      _syncProgress = 0.05;
      _lastSyncResult = null;
    });

    try {
      final client = WildcardSyncClient(baseUrl: _ipController.text.trim());
      final result = await client.executeSync(
        officeIp: _ipController.text.trim(),
        options: {
          'push_health_updates': _pushHealthUpdates,
          'push_sightings': _pushSightings,
          'pull_master_profiles': _pullMasterProfiles,
          'pull_gallery_photos': _pullGalleryPhotos,
          'pull_historical_sightings': _pullHistoricalSightings,
        },
        onProgress: (phase, progress) {
          if (mounted) {
            setState(() {
              _syncPhase = phase;
              _syncProgress = progress;
            });
          }
        },
      );

      await _loadConfig();
      await _loadRecords();

      if (!mounted) return;
      setState(() {
        _lastSyncResult = result;
      });

      if (result.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.green.shade800,
            content: Text(result.summary()),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade900,
            content: Text(result.errorMessage ?? _tr('Sync failed.', 'सिंक अयशस्वी झाले.')),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } on SyncAuthException catch (e) {
      await _loadConfig();
      if (!mounted) return;
      _showTokenRevokedDialog(e.message);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade900,
          content: Text('${_tr('Sync error', 'सिंक त्रुटी')}: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSyncing = false;
          _syncPhase = null;
          _syncProgress = 0.0;
        });
      }
    }
  }

  void _showTokenRevokedDialog(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: deepGreen,
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.orangeAccent),
            const SizedBox(width: 8),
            Text(
              _tr('Authentication Revoked', 'प्रमाणीकरण रद्द केले'),
              style: const TextStyle(color: goldLight, fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ],
        ),
        content: Text(
          message,
          style: const TextStyle(color: white),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: gold, foregroundColor: deepGreen),
            onPressed: () => Navigator.pop(ctx),
            child: Text(_tr('OK / RE-PAIR', 'ठीक आहे / पुन्हा पेअर करा')),
          ),
        ],
      ),
    );
  }

  Future<void> _exportAsCsv() async {
    String csvValue(Object? value) =>
        '"${(value?.toString() ?? '').replaceAll('"', '""')}"';
    final csvData = [
      'Tiger ID,Name,Location,Timestamp,Status,Sync Status',
      ..._queue.map(
        (record) => [
          record['id'],
          record['name'],
          record['location'],
          record['time'],
          record['status'],
          record['syncStatus'],
        ].map(csvValue).join(','),
      ),
    ].join('\n');
    try {
      await Clipboard.setData(ClipboardData(text: csvData));
    } catch (error) {
      debugPrint('[FieldSync] Failed to copy CSV: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: deepGreen,
          content: Text(_tr('Could not copy the CSV.', 'CSV कॉपी करता आली नाही.')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: deepGreen,
        content: Text(
          _tr(
            'Copied ${_queue.length} local records as CSV.',
            '${_queue.length} स्थानिक नोंदी CSV म्हणून कॉपी केल्या.',
          ),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPaired = _officeConfig?.isPaired ?? false;

    return ValueListenableBuilder<bool>(
      valueListenable: DashboardScreen.isMarathiNotifier,
      builder: (context, isMarathi, _) {
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Padding(
            padding: const EdgeInsets.only(top: 106.0),
            child: RefreshIndicator(
              color: deepGreen,
              backgroundColor: gold,
              onRefresh: () async {
                await _loadConfig();
                await _loadRecords();
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                children: [
                  // ── Top Title & Status Badge ──
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _tr('FIELD LAN SYNC', 'फिल्ड लॅन सिंक'),
                        style: const TextStyle(
                          color: goldLight,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isPaired
                              ? Colors.green.withValues(alpha: 0.2)
                              : Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isPaired ? Colors.greenAccent : mutedGrey,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isPaired ? Icons.verified_user_rounded : Icons.link_off_rounded,
                              size: 12,
                              color: isPaired ? Colors.greenAccent : mutedGrey,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isPaired
                                  ? _tr('PAIRED TO OFFICE', 'ऑफिसशी जोडलेले')
                                  : _tr('UNPAIRED', 'अनपेअर'),
                              style: TextStyle(
                                color: isPaired ? Colors.greenAccent : mutedGrey,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // ── Section 1: Office PC Network & Pairing Card ──
                  _buildGlassCard(
                    title: _tr('OFFICE PC CONNECTION & PAIRING', 'ऑफिस पीसी कनेक्शन व पेअरिंग'),
                    icon: Icons.router_rounded,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // IP Address Input Row
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _ipController,
                                style: const TextStyle(color: white, fontSize: 13),
                                decoration: InputDecoration(
                                  labelText: _tr('Office PC IP Address', 'ऑफिस पीसी आयपी पत्ता'),
                                  labelStyle: const TextStyle(color: goldLight, fontSize: 11),
                                  hintText: '10.39.230.165 or 192.168.43.184',
                                  hintStyle: TextStyle(color: mutedGrey.withValues(alpha: 0.6)),
                                  prefixIcon: const Icon(Icons.wifi_rounded, color: gold, size: 18),
                                  filled: true,
                                  fillColor: Colors.black.withValues(alpha: 0.3),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(color: gold.withValues(alpha: 0.4)),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: gold),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              onPressed: _saveIpAddress,
                              tooltip: _tr('Save IP', 'आयपी सेव्ह करा'),
                              icon: const Icon(Icons.save_rounded, color: gold),
                              style: IconButton.styleFrom(
                                backgroundColor: gold.withValues(alpha: 0.15),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              onPressed: _isTestingConnection ? null : _testConnection,
                              tooltip: _tr('Test Connection', 'कनेक्शन तपासा'),
                              icon: _isTestingConnection
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: gold),
                                    )
                                  : const Icon(Icons.network_check_rounded, color: gold),
                              style: IconButton.styleFrom(
                                backgroundColor: gold.withValues(alpha: 0.15),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ],
                        ),

                        // Connection Test Result Banner
                        if (_connectionTestResult != null) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: (_isConnectionSuccess == true ? Colors.green : Colors.red)
                                  .withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: (_isConnectionSuccess == true ? Colors.greenAccent : Colors.redAccent)
                                    .withValues(alpha: 0.5),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _isConnectionSuccess == true
                                      ? Icons.check_circle_rounded
                                      : Icons.wifi_off_rounded,
                                  color: _isConnectionSuccess == true ? Colors.greenAccent : Colors.redAccent,
                                  size: 16,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _connectionTestResult!,
                                    style: TextStyle(
                                      color: _isConnectionSuccess == true ? Colors.greenAccent : Colors.redAccent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // LAN Sync Guidance Notice
                        Container(
                          margin: const EdgeInsets.only(top: 8, bottom: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: deepGreen.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: gold.withValues(alpha: 0.25)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.info_outline_rounded, color: gold, size: 14),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _tr(
                                    'Connect phone to Wi-Fi/Hotspot (not Mobile Data). Verify IP matches your friend\'s PC.',
                                    'फोन वाय-फाय/हॉटस्पॉटशी जोडा (मोबाइल डेटा नाही). आयपी मित्राच्या पीसीशी जुळत असल्याची खात्री करा.',
                                  ),
                                  style: const TextStyle(color: goldLight, fontSize: 10),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Device Info Snippet
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: gold.withValues(alpha: 0.25)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.phone_android_rounded, color: mutedGrey, size: 16),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${_officeConfig?.deviceName ?? SyncService.defaultDeviceName}  •  '
                                  'ID: ${_officeConfig?.deviceId.substring(0, 8) ?? '...'}',
                                  style: const TextStyle(color: mutedGrey, fontSize: 11),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              InkWell(
                                onTap: () {
                                  if (_officeConfig != null) {
                                    Clipboard.setData(ClipboardData(text: _officeConfig!.deviceId));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: deepGreen,
                                        content: Text(_tr('Device ID copied!', 'डिव्हाइस आयडी कॉपी केला!')),
                                        duration: const Duration(seconds: 2),
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  }
                                },
                                borderRadius: BorderRadius.circular(6),
                                child: const Padding(
                                  padding: EdgeInsets.all(6),
                                  child: Icon(Icons.copy_rounded, color: gold, size: 15),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Pairing Controls
                        if (isPaired) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.green.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.greenAccent.withValues(alpha: 0.4)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.shield_rounded, color: Colors.greenAccent, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _tr('Device Token Active', 'डिव्हाइस टोकन सक्रिय'),
                                        style: const TextStyle(
                                          color: Colors.greenAccent,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _tr('Ready for LAN exchange with Office PC.', 'ऑफिस पीसी सोबत लॅन देवाणघेवाणीसाठी सज्ज.'),
                                        style: TextStyle(color: white.withValues(alpha: 0.8), fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: _unpairDevice,
                                  icon: const Icon(Icons.link_off_rounded, size: 14, color: Colors.orangeAccent),
                                  label: Text(
                                    _tr('Unpair', 'अनपेअर'),
                                    style: const TextStyle(color: Colors.orangeAccent, fontSize: 11),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _pairingCodeController,
                                  style: const TextStyle(color: white, fontSize: 13),
                                  decoration: InputDecoration(
                                    labelText: _tr('Pairing Code', 'पेअरिंग कोड'),
                                    labelStyle: const TextStyle(color: goldLight, fontSize: 11),
                                    hintText: 'e.g. 849201',
                                    hintStyle: TextStyle(color: mutedGrey.withValues(alpha: 0.6)),
                                    prefixIcon: const Icon(Icons.key_rounded, color: gold, size: 18),
                                    filled: true,
                                    fillColor: Colors.black.withValues(alpha: 0.3),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(color: gold.withValues(alpha: 0.4)),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: const BorderSide(color: gold),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                onPressed: _isPairing ? null : _pairDevice,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: gold,
                                  foregroundColor: deepGreen,
                                  minimumSize: const Size(80, 48),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: _isPairing
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: deepGreen),
                                      )
                                    : Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.lock_outline_rounded, size: 14),
                                          const SizedBox(width: 4),
                                          Text(
                                            _tr('PAIR & LOCK DEVICE', 'पेअर व लॉक करा'),
                                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11),
                                          ),
                                        ],
                                      ),
                              ),
                            ],
                          ),
                          if (_pairingError != null) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.red.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 18),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _pairingError!,
                                      style: const TextStyle(color: Colors.white, fontSize: 11, height: 1.4),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // ── Section 2: Selective Synchronization Options (Checkboxes) ──
                  _buildGlassCard(
                    title: _tr('SELECTIVE DATA EXCHANGE', 'निवडक डेटा देवाणघेवाण'),
                    icon: Icons.checklist_rounded,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Subtitle: Send to Office PC
                        _buildSectionHeader(_tr('SEND TO OFFICE PC (PUSH)', 'ऑफिस पीसी कडे पाठवा (पुश)')),
                        _buildCheckboxRow(
                          title: _tr(
                            'Field Vaccination & Health Updates',
                            'फील्ड लसीकरण आणि आरोग्य अद्यतने',
                          ),
                          subtitle: _tr(
                            'Pushes local status edits, notes, and medical tags.',
                            'स्थानिक स्थिती, नोंदी आणि वैद्यकीय टॅग पाठवतो.',
                          ),
                          value: _pushHealthUpdates,
                          onChanged: (val) => setState(() => _pushHealthUpdates = val ?? true),
                        ),
                        _buildCheckboxRow(
                          title: _tr(
                            'New Field Sightings & GPS Logs',
                            'नवीन फील्ड नोंदी आणि जीपीएस नोंदी',
                          ),
                          subtitle: _tr(
                            'Pushes un-synced field encounters with camera station logs.',
                            'कॅमेरा स्टेशन नोंदींसह अन-सिंक फील्ड नोंदी पाठवतो.',
                          ),
                          value: _pushSightings,
                          onChanged: (val) => setState(() => _pushSightings = val ?? true),
                        ),

                        const SizedBox(height: 12),
                        const Divider(color: Colors.white24, height: 1),
                        const SizedBox(height: 12),

                        // Subtitle: Request from Office PC
                        _buildSectionHeader(_tr('REQUEST FROM OFFICE PC (PULL)', 'ऑफिस पीसी कडून मिळवा (पुल)')),
                        _buildCheckboxRow(
                          title: _tr(
                            'New Master Tiger Profiles & 512-D Vectors',
                            'नवीन मास्टर वाघ प्रोफाइल व 512-डी व्हेक्टर',
                          ),
                          subtitle: _tr(
                            'Pulls new tiger IDs and canonical biometric embeddings.',
                            'नवीन वाघ आयडी आणि कॅनॉनिकल बायोमेट्रिक व्हेक्टर आणतो.',
                          ),
                          value: _pullMasterProfiles,
                          onChanged: (val) => setState(() => _pullMasterProfiles = val ?? true),
                        ),
                        _buildCheckboxRow(
                          title: _tr(
                            'Multi-Angle Reference Gallery Photos',
                            'अनेक कोनांमधील संदर्भ गॅलरी फोटो',
                          ),
                          subtitle: _tr(
                            'Downloads exemplar images for offline biometric comparison.',
                            'ऑफलाइन बायोमेट्रिक पडताळणीसाठी संदर्भ फोटो डाउनलोड करतो.',
                          ),
                          value: _pullGalleryPhotos,
                          onChanged: (val) => setState(() => _pullGalleryPhotos = val ?? true),
                        ),
                        _buildCheckboxRow(
                          title: _tr(
                            'Full Historical Sightings Ledger',
                            'संपूर्ण ऐतिहासिक नोंदी लेजर',
                          ),
                          subtitle: _tr(
                            'Pulls past reserve sightings (leaves unchecked to save storage).',
                            'मागील सर्व नोंदी आणतो (स्टोरेज वाचवण्यासाठी अनचेक ठेवा).',
                          ),
                          value: _pullHistoricalSightings,
                          onChanged: (val) => setState(() => _pullHistoricalSightings = val ?? false),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // ── Section 3: LAN Sync Trigger & Live Radar Card ──
                  _buildGlassCard(
                    title: _tr('LAN SYNC EXECUTION', 'लॅन सिंक प्रक्रिया'),
                    icon: Icons.sync_rounded,
                    child: Column(
                      children: [
                        // Radar Animation Container
                        Container(
                          height: 120,
                          width: 120,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isPaired ? gold : mutedGrey.withValues(alpha: 0.4),
                              width: 1.5,
                            ),
                            gradient: RadialGradient(
                              colors: [
                                isPaired ? gold.withValues(alpha: 0.25) : Colors.transparent,
                                Colors.transparent,
                              ],
                            ),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 80,
                                height: 80,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: (isPaired ? gold : mutedGrey).withValues(alpha: 0.5),
                                  ),
                                ),
                              ),
                              Icon(
                                _isSyncing ? Icons.sync_rounded : Icons.radar_rounded,
                                color: isPaired ? gold : mutedGrey,
                                size: 36,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Dynamic Status / Progress Text
                        if (_isSyncing) ...[
                          Text(
                            _syncPhase ?? _tr('Synchronizing...', 'सिंक होत आहे...'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: goldLight,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 10),
                          LinearProgressIndicator(
                            value: _syncProgress > 0 ? _syncProgress : null,
                            color: gold,
                            backgroundColor: Colors.black.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(6),
                            minHeight: 6,
                          ),
                          const SizedBox(height: 16),
                        ] else ...[
                          // Pending SQLite changes badge
                          Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: (_pendingCounts['total'] ?? 0) > 0
                                  ? gold.withValues(alpha: 0.12)
                                  : Colors.black.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: (_pendingCounts['total'] ?? 0) > 0
                                    ? gold.withValues(alpha: 0.4)
                                    : mutedGrey.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  (_pendingCounts['total'] ?? 0) > 0
                                      ? Icons.pending_actions_rounded
                                      : Icons.check_circle_outline_rounded,
                                  color: (_pendingCounts['total'] ?? 0) > 0 ? gold : Colors.greenAccent,
                                  size: 18,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        (_pendingCounts['total'] ?? 0) > 0
                                            ? _tr(
                                                'Pending SQLite Changes: ${_pendingCounts['total']}',
                                                'प्रलंबित SQLite बदल: ${_pendingCounts['total']}',
                                              )
                                            : _tr(
                                                'SQLite Database Up to Date',
                                                'SQLite डेटाबेस अद्ययावत आहे',
                                              ),
                                        style: TextStyle(
                                          color: (_pendingCounts['total'] ?? 0) > 0 ? goldLight : Colors.greenAccent,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${_pendingCounts['sightings'] ?? 0} ${_tr('sightings', 'नोंदी')}, '
                                        '${_pendingCounts['tigers'] ?? 0} ${_tr('vaccination/health edits', 'लसीकरण/आरोग्य बदल')}',
                                        style: const TextStyle(color: mutedGrey, fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          Text(
                            !isPaired
                                ? _tr('Device unpaired. Pair with Office PC above.', 'डिव्हाइस अनपेअर आहे. वरील ऑफिस पीसीशी पेअर करा.')
                                : _lastSyncResult != null
                                    ? _lastSyncResult!.summary()
                                    : _tr(
                                        '${_pendingCounts['total'] ?? _queue.length} local records ready to sync.',
                                        '${_pendingCounts['total'] ?? _queue.length} स्थानिक नोंदी सिंकसाठी तयार आहेत.',
                                      ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: !isPaired ? mutedGrey : white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (_officeConfig?.lastSyncTime != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              '${_tr('Last Synced', 'शेवटचे सिंक')}: '
                              '${_officeConfig!.lastSyncTime!.toLocal().toString().split('.').first}',
                              style: const TextStyle(color: mutedGrey, fontSize: 11),
                            ),
                          ],
                          const SizedBox(height: 16),
                        ],

                        // Main Sync Button
                        ElevatedButton.icon(
                          onPressed: (_isSyncing || !isPaired) ? null : _triggerSync,
                          icon: _isSyncing
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: deepGreen,
                                  ),
                                )
                              : const Icon(Icons.bolt_rounded),
                          label: Text(
                            _isSyncing
                                ? _tr('SYNCING IN PROGRESS...', 'सिंक सुरू आहे...')
                                : _tr('SYNC WITH CENTRAL WORKSTATION', 'मध्यवर्ती वर्कस्टेशनशी सिंक करा'),
                            style: const TextStyle(letterSpacing: 1),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: gold,
                            foregroundColor: deepGreen,
                            disabledBackgroundColor: gold.withValues(alpha: 0.4),
                            disabledForegroundColor: deepGreen.withValues(alpha: 0.5),
                            minimumSize: const Size.fromHeight(54),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                            ),
                            elevation: 8,
                            shadowColor: gold.withValues(alpha: 0.3),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Export Queue Button ──
                  OutlinedButton.icon(
                    onPressed: _exportAsCsv,
                    icon: const Icon(Icons.download_rounded, size: 20),
                    label: Text(
                      _tr('COPY QUEUE AS CSV', 'रांग CSV म्हणून कॉपी करा'),
                      style: const TextStyle(letterSpacing: 1),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: goldLight,
                      backgroundColor: Colors.black.withValues(alpha: 0.4),
                      minimumSize: const Size.fromHeight(50),
                      side: BorderSide(color: gold.withValues(alpha: 0.6), width: 1.5),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // ── Local Queue Header ──
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${_tr('LOCAL QUEUE', 'स्थानिक रांग')} (${_queue.length})',
                          style: const TextStyle(
                            color: mutedGrey,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.refresh_rounded, color: gold, size: 18),
                          onPressed: _loadRecords,
                          tooltip: _tr('Refresh list', 'यादी रिफ्रेश करा'),
                        ),
                      ],
                    ),
                  ),

                  // ── Local Queue List ──
                  if (_queue.isEmpty && !_isLoading && _loadError == null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: Text(
                          _tr(
                            'No local sightings are waiting in the queue.',
                            'रांगेत कोणत्याही स्थानिक नोंदी नाहीत.',
                          ),
                          style: const TextStyle(color: mutedGrey),
                        ),
                      ),
                    )
                  else
                    for (final record in _queue) ...[
                      _buildQueueCard(record),
                      const SizedBox(height: 12),
                    ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ── Helper UI Widgets ──

  Widget _buildGlassCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.52),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: gold.withValues(alpha: 0.7), width: 1.3),
        boxShadow: [
          BoxShadow(
            color: gold.withValues(alpha: 0.1),
            blurRadius: 16,
            spreadRadius: 1,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(icon, color: gold, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: goldLight,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, top: 4),
      child: Text(
        title,
        style: const TextStyle(
          color: gold,
          fontSize: 10,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _buildCheckboxRow({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool?> onChanged,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 22,
              height: 22,
              margin: const EdgeInsets.only(top: 2),
              decoration: BoxDecoration(
                color: value ? gold : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: value ? gold : gold.withValues(alpha: 0.6),
                  width: 1.5,
                ),
              ),
              child: value
                  ? const Icon(Icons.check_rounded, size: 16, color: deepGreen)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: mutedGrey.withValues(alpha: 0.9),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQueueCard(Map<String, dynamic> record) {
    final id = record['id']?.toString() ?? 'UNK';
    final name = record['name']?.toString() ?? 'Unidentified tiger';
    final location = record['location']?.toString() ?? 'Unknown location';
    final time = record['time']?.toString() ?? '';
    final syncStatus = record['syncStatus']?.toString() ?? 'LOCAL';
    final isSynced = syncStatus == 'SYNCED_DESKTOP';

    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isSynced
              ? Colors.greenAccent.withValues(alpha: 0.4)
              : gold.withValues(alpha: 0.5),
          width: 1.2,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  constraints: const BoxConstraints(maxWidth: 68),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: gold.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: gold.withValues(alpha: 0.5)),
                  ),
                  child: Text(
                    id,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: gold,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: white,
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined, color: mutedGrey, size: 12),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '$location  •  $time',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: mutedGrey, fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: isSynced
                        ? Colors.green.withValues(alpha: 0.18)
                        : gold.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSynced
                          ? Colors.greenAccent.withValues(alpha: 0.6)
                          : gold.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    isSynced
                        ? _tr('SYNCED', 'सिंक झाले')
                        : _tr('QUEUED', 'रांगेत'),
                    style: TextStyle(
                      color: isSynced ? Colors.greenAccent : goldLight,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
