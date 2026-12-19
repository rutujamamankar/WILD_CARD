import 'dart:ui';

import 'package:flutter/material.dart';

import '../services/database_service.dart';
import 'dashboard_screen.dart';

class SightingsLedgerPage extends StatefulWidget {
  const SightingsLedgerPage({super.key});

  static final List<Map<String, dynamic>> records = [];

  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static Future<void> reloadRecords() async {
    final sightings = await DatabaseService.getAllSightings();
    records
      ..clear()
      ..addAll(
        sightings.map((sighting) {
          final tigerId = sighting['tiger_id']?.toString();
          final hasVerifiedIdentity =
              (sighting['verified_flag'] == 1 ||
                  sighting['verified_flag'] == true) &&
              tigerId != null &&
              sighting['common_name'] != null;
          final status = hasVerifiedIdentity
              ? 'Confirmed'
              : tigerId == null
              ? 'Unidentified'
              : 'Needs review';
          final zone = sighting['range_zone']?.toString().toUpperCase();
          return {
            'id': hasVerifiedIdentity ? tigerId : 'UNK',
            'name': hasVerifiedIdentity
                ? sighting['common_name'].toString()
                : (sighting['suggested_tiger_id'] != null
                    ? 'Suggested: ${sighting['suggested_tiger_id']}'
                    : 'Unidentified tiger'),
            'location':
                sighting['sub_range']?.toString() ??
                sighting['station_id']?.toString() ??
                'Unknown location',
            'zone': zone == 'CORE'
                ? 'Core zone'
                : zone == 'BUFFER'
                ? 'Buffer zone'
                : 'Unknown zone',
            'recordId': 'S-${sighting['sighting_id']}',
            'time': sighting['sighting_timestamp']?.toString() ?? '',
            'status': status,
            'syncStatus': sighting['sync_status']?.toString() ?? 'LOCAL',
          };
        }),
      );
    revision.value++;
  }

  // Dynamic Card Content Translation Helper
  static String translateValue(String val) {
    if (!DashboardScreen.isMarathiNotifier.value) return val;

    const Map<String, String> dict = {
      'Unidentified tiger': 'अनोळखी वाघ',
      // Locations
      'Moharli': 'मोहर्ली',
      'Pandharpauni': 'पांढरपौनी',
      'Kolara': 'कोलारा',
      'Tadoba Lake': 'ताडोबा तलाव',
      'Navegaon': 'नवेगाव',
      'Agarzari': 'अगरझरी',
      'Jamni': 'जामनी',
      // Zones & Status
      'Core zone': 'कोअर झोन',
      'Buffer zone': 'बफर झोन',
      'Confirmed': 'निश्चित',
      'Needs review': 'तपासणी आवश्यक',
      'Unidentified': 'अनोळखी',
    };

    if (dict.containsKey(val)) return dict[val]!;

    // Translate Timestamps & Digits
    String res = val
        .replaceAll('Today', 'आज')
        .replaceAll('Yesterday', 'काल')
        .replaceAll('2 days ago', '२ दिवसांपूर्वी')
        .replaceAll('3 days ago', '३ दिवसांपूर्वी')
        .replaceAll('4 days ago', '४ दिवसांपूर्वी')
        .replaceAll('days ago', 'दिवसांपूर्वी');

    const enDigits = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const mrDigits = ['०', '१', '२', '३', '४', '५', '६', '७', '८', '९'];
    for (int i = 0; i < 10; i++) {
      res = res.replaceAll(enDigits[i], mrDigits[i]);
    }
    return res;
  }

  @override
  State<SightingsLedgerPage> createState() => _SightingsLedgerPageState();
}

class _SightingsLedgerPageState extends State<SightingsLedgerPage> {
  static const Color white = Color(0xFFFFFFFF);
  static const Color gold = Color(0xFFE2B653);
  static const Color goldLight = Color(0xFFF9DFA5);
  static const Color mutedGrey = Color(0xFFA3A39B);
  static const Color alertOrange = Color(0xFFE6A817);

  String _tr(String en, String mr) => DashboardScreen.tr(en, mr);
  String _tv(String val) => SightingsLedgerPage.translateValue(val);

  @override
  void initState() {
    super.initState();
    SightingsLedgerPage.revision.addListener(_refreshRecords);
    DatabaseService.sightingsRevision.addListener(_handleSightingsDbChange);
    _loadRecords();
  }

  void _handleSightingsDbChange() {
    if (mounted) {
      SightingsLedgerPage.reloadRecords();
    }
  }

  Future<void> _loadRecords() async {
    try {
      await SightingsLedgerPage.reloadRecords();
      if (mounted) setState(() => _loadError = null);
    } catch (error) {
      debugPrint('[Sightings] Failed to load SQLite records: $error');
      if (mounted) setState(() => _loadError = error.toString());
    }
  }

  void _refreshRecords() {
    if (mounted) setState(() {});
  }

  String _searchQuery = '';
  String _filterType = 'All sightings';
  String? _loadError;
  final TextEditingController _searchController = TextEditingController();

  final List<String> _filterOptions = [
    'All sightings',
    'Confirmed',
    'Needs review',
    'Unidentified',
  ];

  List<Map<String, dynamic>> get _filteredSightings {
    return SightingsLedgerPage.records.where((s) {
      final q = _searchQuery.toLowerCase();
      final matchesSearch =
          q.isEmpty ||
          (s['name'] as String).toLowerCase().contains(q) ||
          _tv(s['name'] as String).toLowerCase().contains(q) ||
          (s['id'] as String).toLowerCase().contains(q) ||
          (s['location'] as String).toLowerCase().contains(q) ||
          _tv(s['location'] as String).toLowerCase().contains(q) ||
          (s['recordId'] as String).toLowerCase().contains(q);
      final matchesFilter =
          _filterType == 'All sightings' || s['status'] == _filterType;
      return matchesSearch && matchesFilter;
    }).toList();
  }

  Color _statusColor(String status) {
    if (status == 'Confirmed') return Colors.greenAccent;
    if (status == 'Needs review') return alertOrange;
    return mutedGrey;
  }

  @override
  void dispose() {
    SightingsLedgerPage.revision.removeListener(_refreshRecords);
    DatabaseService.sightingsRevision.removeListener(_handleSightingsDbChange);
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: DashboardScreen.isMarathiNotifier,
      builder: (context, isMarathi, _) {
        final filtered = _filteredSightings;
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Padding(
            padding: const EdgeInsets.only(top: 106.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Search bar ──
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                      child: TextField(
                        controller: _searchController,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        style: const TextStyle(
                          color: white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: InputDecoration(
                          hintText: _tr(
                            'Search sightings...',
                            'निरीक्षणे शोधा...',
                          ),
                          hintStyle: const TextStyle(
                            color: mutedGrey,
                            fontSize: 14,
                          ),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: gold,
                            size: 22,
                          ),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    color: mutedGrey,
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: Colors.black.withValues(alpha: 0.4),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide(
                              color: gold.withValues(alpha: 0.3),
                              width: 1,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide(
                              color: gold.withValues(alpha: 0.3),
                              width: 1,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: const BorderSide(
                              color: gold,
                              width: 1.5,
                            ),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 15,
                            horizontal: 4,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // ── Filter & Title Row ──
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: gold.withValues(alpha: 0.3),
                              width: 1,
                            ),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _filterType,
                              isExpanded: true,
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: goldLight,
                              ),
                              style: const TextStyle(
                                color: white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                              dropdownColor: const Color(0xFF162A20),
                              borderRadius: BorderRadius.circular(14),
                              items: _filterOptions
                                  .map(
                                    (f) => DropdownMenuItem(
                                      value: f,
                                      child: Text(
                                        f == 'All sightings'
                                            ? _tr(
                                                'All sightings',
                                                'सर्व निरीक्षणे',
                                              )
                                            : f == 'Confirmed'
                                            ? _tr('Confirmed', 'निश्चित')
                                            : f == 'Needs review'
                                            ? _tr(
                                                'Needs review',
                                                'तपासणी आवश्यक',
                                              )
                                            : _tr('Unidentified', 'अनोळखी'),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) setState(() => _filterType = v);
                              },
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: gold.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: gold.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          '${_tv(filtered.length.toString())} ${_tr('records', 'नोंदी')}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: goldLight,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // ── List ──
                Expanded(
                  child: filtered.isEmpty
                      ? _loadError == null
                            ? _buildEmptyState()
                            : Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Text(
                                    '${_tr('Could not load sightings from SQLite', 'SQLite मधून निरीक्षणे लोड झाली नाहीत')}: $_loadError',
                                    style: const TextStyle(color: alertOrange),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                          itemCount: filtered.length,
                          itemBuilder: (ctx, i) =>
                              _buildSightingCard(filtered[i]),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSightingCard(Map<String, dynamic> s) {
    final String status = s['status'] as String;
    final String id = s['id'] as String;
    final bool isUnknown = id == 'UNK';
    final String translatedStatus = status == 'Confirmed'
        ? _tr('CONFIRMED', 'निश्चित')
        : _tr('NEEDS REVIEW', 'तपासणी आवश्यक');

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: gold.withValues(alpha: 0.5), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: gold.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            color: Colors.black.withValues(alpha: 0.45),
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SightingDetailScreen(
                    sighting: s,
                    onUpdate: () => setState(() {}),
                  ),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isUnknown
                                ? Colors.black.withValues(alpha: 0.4)
                                : gold.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isUnknown
                                  ? mutedGrey
                                  : gold.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Text(
                            isUnknown ? _tr('UNIDENTIFIED', 'अनोळखी') : id,
                            style: TextStyle(
                              color: isUnknown ? mutedGrey : gold,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: _statusColor(status),
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: _statusColor(status)
                                          .withValues(alpha: 0.5),
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  translatedStatus,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(
                                    color: white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _tv(s['name'] as String), // Translated Tiger Name
                      style: const TextStyle(
                        color: white,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          color: gold,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${_tv(s['location'] as String)}  •  ${_tv(s['zone'] as String)}', // Translated Location & Zone
                            style: const TextStyle(
                              color: mutedGrey,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Divider(
                      color: gold.withValues(alpha: 0.2),
                      height: 1,
                      thickness: 1,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            s['recordId'] as String,
                            style: const TextStyle(
                              color: mutedGrey,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              const Icon(
                                Icons.access_time_rounded,
                                color: mutedGrey,
                                size: 14,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  _tv(s['time'] as String),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(
                                    color: goldLight,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: gold.withValues(alpha: 0.3)),
            ),
            child: const Icon(Icons.search_off_rounded, color: gold, size: 40),
          ),
          const SizedBox(height: 18),
          Text(
            _tr('No sightings found', 'कोणतीही निरीक्षणे सापडली नाहीत'),
            style: const TextStyle(
              color: white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _tr(
              'Try adjusting your search or filter.',
              'तुमचा शोध किंवा फिल्टर बदलून पहा.',
            ),
            style: const TextStyle(color: mutedGrey, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class SightingDetailScreen extends StatefulWidget {
  final Map<String, dynamic> sighting;
  final VoidCallback onUpdate;

  const SightingDetailScreen({
    super.key,
    required this.sighting,
    required this.onUpdate,
  });

  @override
  State<SightingDetailScreen> createState() => _SightingDetailScreenState();
}

class _SightingDetailScreenState extends State<SightingDetailScreen> {
  static const Color white = Color(0xFFFFFFFF);
  static const Color deepGreen = Color(0xFF162A20);
  static const Color gold = Color(0xFFE2B653);
  static const Color goldLight = Color(0xFFF9DFA5);
  static const Color mutedGrey = Color(0xFFA3A39B);
  static const Color alertOrange = Color(0xFFE6A817);

  String _tr(String en, String mr) => DashboardScreen.tr(en, mr);
  String _tv(String val) => SightingsLedgerPage.translateValue(val);

  Color _statusColor(String status) {
    if (status == 'Confirmed') return Colors.greenAccent;
    if (status == 'Needs review') return alertOrange;
    return mutedGrey;
  }

  void _showEditDialog() {
    final nameController = TextEditingController(text: widget.sighting['name']);
    final locationController = TextEditingController(
      text: widget.sighting['location'],
    );
    final zoneController = TextEditingController(text: widget.sighting['zone']);
    String selectedStatus = widget.sighting['status'];

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF101411),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: BorderSide(
                  color: gold.withValues(alpha: 0.5),
                  width: 1.5,
                ),
              ),
              title: Text(
                _tr('Edit Sighting Record', 'निरीक्षण नोंद संपादित करा'),
                style: const TextStyle(
                  color: goldLight,
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      style: const TextStyle(color: white),
                      decoration: _dialogInputDecoration(
                        _tr('Tiger Name / ID', 'वाघाचे नाव / आयडी'),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: locationController,
                      style: const TextStyle(color: white),
                      decoration: _dialogInputDecoration(
                        _tr('Location', 'स्थान'),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: zoneController,
                      style: const TextStyle(color: white),
                      decoration: _dialogInputDecoration(_tr('Zone', 'झोन')),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: selectedStatus,
                      dropdownColor: deepGreen,
                      style: const TextStyle(
                        color: white,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: _dialogInputDecoration(
                        _tr('Verification Status', 'पडताळणी स्थिती'),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: 'Confirmed',
                          child: Text(_tr('Confirmed', 'निश्चित')),
                        ),
                        DropdownMenuItem(
                          value: 'Needs review',
                          child: Text(_tr('Needs review', 'तपासणी आवश्यक')),
                        ),
                        DropdownMenuItem(
                          value: 'Unidentified',
                          child: Text(_tr('Unidentified', 'अनोळखी')),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedStatus = val);
                        }
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(
                    _tr('CANCEL', 'रद्द करा'),
                    style: const TextStyle(
                      color: mutedGrey,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: gold,
                    foregroundColor: deepGreen,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    setState(() {
                      widget.sighting['name'] = nameController.text.trim();
                      widget.sighting['location'] = locationController.text
                          .trim();
                      widget.sighting['zone'] = zoneController.text.trim();
                      widget.sighting['status'] = selectedStatus;
                    });
                    widget.onUpdate();
                    Navigator.pop(dialogContext);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          _tr(
                            'Sighting updated successfully',
                            'निरीक्षण यशस्वीरित्या अद्ययावत केले',
                          ),
                        ),
                        backgroundColor: deepGreen,
                      ),
                    );
                  },
                  child: Text(
                    _tr('SAVE CHANGES', 'बदल जतन करा'),
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  InputDecoration _dialogInputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: mutedGrey, fontSize: 13),
      filled: true,
      fillColor: Colors.black.withValues(alpha: 0.3),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: gold.withValues(alpha: 0.3)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: gold.withValues(alpha: 0.3)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: gold, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: DashboardScreen.isMarathiNotifier,
      builder: (context, isMarathi, _) {
        final String status = widget.sighting['status'] as String;
        final String id = widget.sighting['id'] as String;
        final bool isUnknown = id == 'UNK';
        final String translatedStatus = status == 'Confirmed'
            ? _tr('CONFIRMED', 'निश्चित')
            : _tr('NEEDS REVIEW', 'तपासणी आवश्यक');

        return Scaffold(
          backgroundColor: Colors.black,
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            leading: Padding(
              padding: const EdgeInsets.all(8.0),
              child: IconButton(
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  color: gold,
                  size: 24,
                ),
                onPressed: () => Navigator.of(context).pop(),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black.withValues(alpha: 0.5),
                ),
              ),
            ),
            title: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: gold.withValues(alpha: 0.3)),
              ),
              child: Text(
                widget.sighting['recordId'] as String,
                style: const TextStyle(
                  color: goldLight,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
            ),
            centerTitle: true,
          ),
          body: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/images/app_bg.png',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    Container(color: const Color(0xFF101411)),
              ),
              Container(color: Colors.black.withValues(alpha: 0.4)),

              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 110, 20, 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Map Card ──
                    Container(
                      height: 220,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: gold.withValues(alpha: 0.6),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: gold.withValues(alpha: 0.1),
                            blurRadius: 20,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(28),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                          child: Stack(
                            children: [
                              CustomPaint(
                                painter: _MapGridPainter(),
                                child: const SizedBox.expand(),
                              ),
                              Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 56,
                                      height: 56,
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.6,
                                        ),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: gold.withValues(alpha: 0.5),
                                          width: 2,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: gold.withValues(alpha: 0.2),
                                            blurRadius: 16,
                                            spreadRadius: 4,
                                          ),
                                        ],
                                      ),
                                      child: const Icon(
                                        Icons.location_on_rounded,
                                        color: gold,
                                        size: 28,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.7,
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: gold.withValues(alpha: 0.3),
                                        ),
                                      ),
                                      child: Text(
                                        '${_tv(widget.sighting['location'] as String)}  •  ${_tv(widget.sighting['zone'] as String)}',
                                        style: const TextStyle(
                                          color: white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ── Info Header ──
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isUnknown
                                ? Colors.black.withValues(alpha: 0.4)
                                : gold.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isUnknown
                                  ? mutedGrey
                                  : gold.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Text(
                            isUnknown ? _tr('UNIDENTIFIED', 'अनोळखी') : id,
                            style: TextStyle(
                              color: isUnknown ? mutedGrey : gold,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: _statusColor(status),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: _statusColor(status)
                                        .withValues(alpha: 0.5),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              translatedStatus,
                              style: const TextStyle(
                                color: white,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    Text(
                      _tv(widget.sighting['name'] as String),
                      style: const TextStyle(
                        color: white,
                        fontSize: 36,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          color: gold,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${_tv(widget.sighting['location'] as String)}  •  ${_tv(widget.sighting['zone'] as String)}',
                          style: const TextStyle(
                            color: mutedGrey,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.access_time_rounded,
                          color: gold,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _tv(widget.sighting['time'] as String),
                          style: const TextStyle(
                            color: mutedGrey,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 32),

                    // ── Details Box ──
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: gold.withValues(alpha: 0.5),
                          width: 1.2,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            color: Colors.black.withValues(alpha: 0.45),
                            child: Column(
                              children: [
                                _detailRow(
                                  _tr('Record ID', 'नोंद आयडी'),
                                  widget.sighting['recordId'] as String,
                                ),
                                _divider(),
                                _detailRow(
                                  _tr('Location', 'स्थान'),
                                  _tv(widget.sighting['location'] as String),
                                ),
                                _divider(),
                                _detailRow(
                                  _tr('Zone', 'झोन'),
                                  _tv(widget.sighting['zone'] as String),
                                ),
                                _divider(),
                                _detailRow(
                                  _tr('Time', 'वेळ'),
                                  _tv(widget.sighting['time'] as String),
                                ),
                                _divider(),
                                _detailRow(
                                  _tr('Verification', 'पडताळणी'),
                                  _tv(status),
                                ),
                                _divider(),
                                _detailRow(
                                  _tr('Tiger ID', 'वाघ आयडी'),
                                  isUnknown
                                      ? _tr('Unidentified', 'अनोळखी')
                                      : id,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 32),

                    // ── Actions ──
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _showEditDialog,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: goldLight,
                              side: BorderSide(
                                color: gold.withValues(alpha: 0.5),
                                width: 1.5,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              backgroundColor: Colors.black.withValues(
                                alpha: 0.3,
                              ),
                            ),
                            icon: const Icon(Icons.edit_outlined, size: 20),
                            label: Text(
                              _tr('EDIT', 'संपादित करा'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              setState(() {
                                widget.sighting['status'] = 'Confirmed';
                              });
                              widget.onUpdate();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    _tr(
                                      'Marked as reviewed & confirmed',
                                      'तपासले आणि निश्चित केले',
                                    ),
                                  ),
                                  backgroundColor: deepGreen,
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: gold,
                              foregroundColor: deepGreen,
                              elevation: 8,
                              shadowColor: gold.withValues(alpha: 0.3),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                            icon: const Icon(
                              Icons.check_circle_outline_rounded,
                              size: 20,
                            ),
                            label: Text(
                              _tr('MARK REVIEWED', 'तपासलेले चिन्हांकित करा'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _detailRow(String label, String value) {
    final lowerLabel = label.toLowerCase();
    final bool isMultiline = value.length > 20 ||
        value.contains('\n') ||
        label.length > 20 ||
        lowerLabel.contains('observation') ||
        lowerLabel.contains('clinical') ||
        lowerLabel.contains('note') ||
        lowerLabel.contains('territory') ||
        lowerLabel.contains('condition') ||
        lowerLabel.contains('similarity') ||
        lowerLabel.contains('vaccination') ||
        lowerLabel.contains('निरीक्षण') ||
        lowerLabel.contains('नोंद') ||
        lowerLabel.contains('स्थिती');

    if (isMultiline) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: mutedGrey,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(
                color: white,
                fontSize: 14,
                fontWeight: FontWeight.w800,
                height: 1.35,
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 5,
            child: Text(
              label,
              softWrap: true,
              style: const TextStyle(
                color: mutedGrey,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 6,
            child: Text(
              value,
              softWrap: true,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: white,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() => Divider(
    color: gold.withValues(alpha: 0.2),
    height: 1,
    thickness: 1,
    indent: 20,
    endIndent: 20,
  );
}

class _MapGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFFE2B653).withValues(alpha: 0.15)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 30) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (double y = 0; y < size.height; y += 30) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }

    final r = Paint()
      ..color = const Color(0xFFE2B653).withValues(alpha: 0.6)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path1 = Path()
      ..moveTo(0, size.height * 0.6)
      ..quadraticBezierTo(
        size.width * 0.4,
        size.height * 0.7,
        size.width,
        size.height * 0.4,
      );

    final path2 = Path()
      ..moveTo(size.width * 0.3, 0)
      ..quadraticBezierTo(
        size.width * 0.2,
        size.height * 0.5,
        size.width * 0.5,
        size.height,
      );

    canvas.drawPath(path1, r);
    canvas.drawPath(path2, r);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
