import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/database_service.dart';
import 'dashboard_screen.dart';
import 'tiger_registration_dialog.dart';

class TigerRegistryPage extends StatefulWidget {
  const TigerRegistryPage({super.key});

  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static Future<void> reloadRecords() async {
    revision.value++;
  }

  // Dynamic Card Content Translation Helper
  static String translateValue(String val) {
    if (!DashboardScreen.isMarathiNotifier.value) return val;

    const Map<String, String> dict = {
      // Territories
      'Kolara range': 'कोलारा रेंज',
      'Pandharpawani core': 'पांढरपौनी कोअर',
      'Moharli range': 'मोहर्ली रेंज',
      'Kolsa range': 'कोळसा रेंज',
      'Zari range': 'झरी रेंज',
      'Alizanza range': 'अलीझंझा रेंज',
      // Demographics & Details
      'Female': 'मादी',
      'Male': 'नर',
      'Adult': 'प्रौढ',
      'Bengal Tiger': 'बंगाल वाघ',
      'Monitored': 'निरीक्षणाखाली',
      'Under Observation': 'निरीक्षणात',
      'Registered profile': 'नोंदणीकृत प्रोफाइल',
      'Left & right': 'डावी आणि उजवी बाजू',
      'Core zone': 'कोअर झोन',
      'Buffer zone': 'बफर झोन',
      'ACTIVE': 'सक्रिय',
      'INACTIVE': 'निष्क्रिय',
      'UNKNOWN': 'अज्ञात',
    };

    if (dict.containsKey(val)) return dict[val]!;

    // Translate Ages & Numbers
    String res = val
        .replaceAll('Adult', 'प्रौढ')
        .replaceAll('years', 'वर्षे')
        .replaceAll('year', 'वर्ष');

    const enDigits = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const mrDigits = ['०', '१', '२', '३', '४', '५', '६', '७', '८', '९'];
    for (int i = 0; i < 10; i++) {
      res = res.replaceAll(enDigits[i], mrDigits[i]);
    }
    return res;
  }

  @override
  State<TigerRegistryPage> createState() => _TigerRegistryPageState();
}

class _TigerRegistryPageState extends State<TigerRegistryPage> {
  static const Color white = Color(0xFFFFFFFF);
  static const Color gold = Color(0xFFE2B653);
  static const Color goldLight = Color(0xFFF9DFA5);
  static const Color mutedGrey = Color(0xFFA3A39B);
  static const Color alertOrange = Color(0xFFE6A817);

  final TextEditingController _searchController = TextEditingController();

  String _selectedStatus = 'All';

  String _tr(String en, String mr) => DashboardScreen.tr(en, mr);
  String _tv(String val) => TigerRegistryPage.translateValue(val);

  List<Map<String, dynamic>> _tigers = [];
  int _totalTigerCount = 0;
  bool _isLoading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    TigerRegistryPage.revision.addListener(_handleRevision);
    DatabaseService.tigersRevision.addListener(_handleRevision);
    _loadTigers();
  }

  void _handleRevision() {
    if (mounted) {
      _loadTigers();
    }
  }

  Future<void> _loadTigers() async {
    try {
      final rows = await DatabaseService.getRegisteredTigers();
      final count = await DatabaseService.getTigerCount();
      final tigers = rows
          .map((row) {
            final sex = row['sex']?.toString().toUpperCase() ?? 'UNKNOWN';
            final embeddingBytes = row['embedding_bytes'] as int?;
            final dimensions = embeddingBytes == null
                ? null
                : embeddingBytes ~/ 4;
            final flankCoverage = row['flank_coverage']?.toString() ?? '';
            final tid = row['tiger_id']?.toString() ?? '';
            final commonName = row['common_name']?.toString() ?? 'Unlabelled tiger';
            final rawPath = row['primary_image_path'] as String?;
            final resolvedImage = DatabaseService.resolveTigerPhotoAsset(
              tigerId: tid,
              commonName: commonName,
              dbPath: rawPath,
            ) ?? rawPath ?? '';

            return <String, dynamic>{
              'id': tid,
              'name': commonName,
              'gender': sex == 'MALE'
                  ? 'Male'
                  : sex == 'FEMALE'
                  ? 'Female'
                  : 'Unknown',
              'species': 'Tiger',
              'age': row['first_recorded_date']?.toString() ?? 'Not recorded',
              'territory':
                  row['last_verified_location']?.toString() ??
                  'No verified location',
              'status': row['status']?.toString() ?? 'UNKNOWN',
              'profileStatus': row['status']?.toString() ?? 'UNKNOWN',
              'biometrics': row['biometric_profile_count']?.toString() ?? '0',
              'vectorDimensions': dimensions?.toString() ?? '—',
              'flankCoverage': flankCoverage.isEmpty
                  ? 'Not recorded'
                  : flankCoverage
                        .split(',')
                        .map((side) => side.toLowerCase())
                        .join(' & '),
              'sampleTerritory':
                  row['last_verified_location']?.toString() ??
                  'No verified location',
              'description': row['notes']?.toString().trim().isNotEmpty == true
                  ? row['notes'].toString()
                  : 'No notes recorded.',
              'image': resolvedImage,
            };
          })
          .toList(growable: false);
      if (!mounted) return;
      setState(() {
        _tigers = tigers;
        _totalTigerCount = count > 0 ? count : tigers.length;
        _isLoading = false;
        _loadError = null;
      });
    } catch (error) {
      debugPrint('[TigerRegistry] Failed to load SQLite records: $error');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = error.toString();
      });
    }
  }

  List<Map<String, dynamic>> get _filteredTigers {
    final query = _searchController.text.trim().toLowerCase();

    return _tigers.where((tiger) {
      final matchesSearch =
          query.isEmpty ||
          tiger['name'].toString().toLowerCase().contains(query) ||
          _tv(tiger['name'].toString()).toLowerCase().contains(query) ||
          tiger['id'].toString().toLowerCase().contains(query) ||
          tiger['territory'].toString().toLowerCase().contains(query) ||
          _tv(tiger['territory'].toString()).toLowerCase().contains(query);

      final matchesStatus =
          _selectedStatus == 'All' || tiger['status'] == _selectedStatus;

      return matchesSearch && matchesStatus;
    }).toList();
  }

  @override
  void dispose() {
    TigerRegistryPage.revision.removeListener(_handleRevision);
    DatabaseService.tigersRevision.removeListener(_handleRevision);
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: DashboardScreen.isMarathiNotifier,
      builder: (context, isMarathi, _) {
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Padding(
            padding: const EdgeInsets.only(top: 106.0),
            child: RefreshIndicator(
              color: const Color(0xFF162A20),
              backgroundColor: gold,
              onRefresh: _loadTigers,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: _buildSearch(),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: _buildFilters(),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _tr('Registry Database', 'नोंदणी डेटाबेस'),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: goldLight,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: gold.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: gold.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Text(
                            (_selectedStatus == 'All' &&
                                    _searchController.text.trim().isEmpty)
                                ? '${_tv((_totalTigerCount > 0 ? _totalTigerCount : _tigers.length).toString())} ${_tr((_totalTigerCount > 0 ? _totalTigerCount : _tigers.length) == 1 ? 'Tiger' : 'Tigers', 'वाघ')}'
                                : '${_tv(_filteredTigers.length.toString())} / ${_tv((_totalTigerCount > 0 ? _totalTigerCount : _tigers.length).toString())} ${_tr('Tigers', 'वाघ')}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: goldLight,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_isLoading)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_loadError != null)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          _tr(
                                'Could not load the tiger registry: ',
                                'वाघ नोंदणी लोड करता आली नाही: ',
                              ) +
                              _loadError!,
                          style: const TextStyle(color: white),
                        ),
                      ),
                    ),
                  )
                else if (_filteredTigers.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(30),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.search_off_rounded,
                              size: 52,
                              color: mutedGrey,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _tr(
                                'No tiger records found',
                                'कोणतीही वाघाची नोंद सापडली नाही',
                              ),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: white,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _tr(
                                'Try a different search or filter.',
                                'वेगळा शोध किंवा फिल्टर वापरून पहा.',
                              ),
                              style: const TextStyle(color: mutedGrey),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final tiger = _filteredTigers[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 20),
                          child: _buildTigerCard(tiger),
                        );
                      }, childCount: _filteredTigers.length),
                    ),
                  ),
              ],
            ),
          ),
        ),
        floatingActionButton: Padding(
          padding: const EdgeInsets.only(bottom: 90.0),
          child: FloatingActionButton.extended(
            heroTag: 'register_new_tiger_fab',
            backgroundColor: gold,
            foregroundColor: const Color(0xFF162A20),
            elevation: 8,
            icon: const Icon(
              Icons.add_rounded,
              size: 22,
              color: Color(0xFF162A20),
            ),
            label: Text(
              _tr('REGISTER TIGER', 'नवीन वाघ नोंदणी'),
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
                fontSize: 12,
                color: Color(0xFF162A20),
              ),
            ),
            onPressed: _openManualRegistration,
          ),
        ),
      );
    },
  );
}

  Future<void> _openManualRegistration() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: TigerRegistrationDialog(
          isBottomSheet: true,
          onTigerRegistered: (record) {
            _loadTigers();
          },
        ),
      ),
    );
    if (mounted) {
      _loadTigers();
    }
  }

  Widget _buildSearch() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: TextField(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          style: const TextStyle(color: white, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            hintText: _tr(
              'Search by name, ID, or territory...',
              'नाव, आयडी किंवा परिसराद्वारे शोधा...',
            ),
            hintStyle: const TextStyle(fontSize: 13, color: mutedGrey),
            prefixIcon: const Icon(Icons.search_rounded, color: gold),
            suffixIcon: _searchController.text.isEmpty
                ? null
                : IconButton(
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close_rounded, color: mutedGrey),
                  ),
            filled: true,
            fillColor: Colors.black.withValues(alpha: 0.4),
            contentPadding: const EdgeInsets.symmetric(vertical: 16),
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
              borderSide: const BorderSide(color: gold, width: 1.5),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilters() {
    final statuses =
        _tigers.map((tiger) => tiger['status'].toString()).toSet().toList()
          ..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text(
            _tr('MONITORING STATUS', 'निरीक्षण स्थिती'),
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: mutedGrey,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _filterChip(
              _tr('All', 'सर्व'),
              _selectedStatus == 'All',
              () => setState(() => _selectedStatus = 'All'),
            ),
            for (final status in statuses)
              _filterChip(
                _tv(status),
                _selectedStatus == status,
                () => setState(() => _selectedStatus = status),
              ),
          ],
        ),
      ],
    );
  }

  Widget _filterChip(String label, bool selected, VoidCallback onTap) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: selected
                  ? gold.withValues(alpha: 0.25)
                  : Colors.black.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected ? gold : gold.withValues(alpha: 0.2),
                width: 1,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? goldLight : mutedGrey,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCardImage(String path) {
    final cleanPath = path.trim();
    if (cleanPath.isEmpty) {
      return _fallbackImage();
    }

    if (cleanPath.startsWith('assets/')) {
      return Image.asset(
        cleanPath,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => _fallbackImage(),
      );
    }

    if (cleanPath.startsWith('http://') || cleanPath.startsWith('https://')) {
      return Image.network(
        cleanPath,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => _fallbackImage(),
      );
    }

    try {
      final file = File(cleanPath);
      if (file.existsSync()) {
        return Image.file(
          file,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => _fallbackImage(),
        );
      }
    } catch (_) {}

    return _fallbackImage();
  }

  Widget _fallbackImage() {
    return Container(
      color: const Color(0xFF161F18),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.pets_rounded,
              size: 38,
              color: gold.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 4),
            Text(
              'NO PHOTO',
              style: TextStyle(
                color: goldLight.withValues(alpha: 0.5),
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTigerCard(Map<String, dynamic> tiger) {
    final gender = tiger['gender'].toString();
    final isFemale = gender == 'Female';
    final isMale = gender == 'Male';
    final status = tiger['status'].toString();
    final isActive = status.toUpperCase() == 'ACTIVE';
    final statusColor = isActive ? Colors.greenAccent : alertOrange;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: gold.withValues(alpha: 0.8), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: gold.withValues(alpha: 0.15),
            blurRadius: 20,
            spreadRadius: 2,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.45),
            ),
            child: InkWell(
              onTap: () => _showTigerDetails(tiger),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 120,
                    width: double.infinity,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _buildCardImage(tiger['image'].toString()),
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.8),
                                ],
                                stops: const [0.3, 1.0],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 10,
                          left: 10,
                          child: _buildGlassPill(
                            tiger['id'].toString(),
                            icon: Icons.qr_code_scanner_rounded,
                          ),
                        ),
                        Positioned(
                          top: 10,
                          right: 10,
                          child: _buildGlassPill(
                            _tv(gender),
                            icon: isFemale
                                ? Icons.female_rounded
                                : isMale
                                ? Icons.male_rounded
                                : Icons.help_outline_rounded,
                            iconColor: isFemale
                                ? const Color(0xFFE2859F)
                                : const Color(0xFF7BA6DB),
                          ),
                        ),
                        Positioned(
                          bottom: 10,
                          left: 14,
                          child: Text(
                            _tv(tiger['species'].toString()),
                            style: const TextStyle(
                              color: goldLight,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _tv(
                            tiger['name'].toString(),
                          ), // Translated Tiger Name
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: white,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              size: 14,
                              color: gold,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                _tv(
                                  tiger['territory'].toString(),
                                ), // Translated Territory
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: mutedGrey,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.cake_outlined,
                              size: 13,
                              color: mutedGrey,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${_tr('First recorded', 'प्रथम नोंद')}: ${_tv(tiger['age'].toString())}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: mutedGrey,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Divider(height: 1, color: gold.withValues(alpha: 0.2)),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: statusColor.withValues(alpha: 0.5),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _tv(status),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: white,
                                ),
                              ),
                            ),
                            Text(
                              _tr('VIEW PROFILE', 'प्रोफाइल पहा'),
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: gold,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              size: 14,
                              color: gold,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGlassPill(String text, {IconData? icon, Color? iconColor}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: gold.withValues(alpha: 0.5), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: iconColor ?? gold),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: const TextStyle(
              color: white,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  void _showTigerDetails(Map<String, dynamic> tiger) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TigerDetailScreen(
          tiger: tiger,
          onTigerUpdated: (updatedTiger) {
            _loadTigers();
          },
        ),
      ),
    );
  }
}

class TigerDetailScreen extends StatefulWidget {
  final Map<String, dynamic> tiger;
  final ValueChanged<Map<String, dynamic>>? onTigerUpdated;

  const TigerDetailScreen({
    super.key,
    required this.tiger,
    this.onTigerUpdated,
  });

  @override
  State<TigerDetailScreen> createState() => _TigerDetailScreenState();
}

class _TigerDetailScreenState extends State<TigerDetailScreen> {
  static const Color white = Color(0xFFFFFFFF);
  static const Color deepGreen = Color(0xFF162A20);
  static const Color gold = Color(0xFFE2B653);
  static const Color goldLight = Color(0xFFF9DFA5);
  static const Color mutedGrey = Color(0xFFA3A39B);

  late Map<String, dynamic> _tiger;

  @override
  void initState() {
    super.initState();
    _tiger = Map<String, dynamic>.from(widget.tiger);
    _loadFullTiger();
  }

  Future<void> _loadFullTiger() async {
    final tid = _tiger['id']?.toString() ?? '';
    if (tid.isEmpty) return;
    try {
      final record = await DatabaseService.getTigerById(tid);
      if (record != null && mounted) {
        final resolvedImg = DatabaseService.resolveTigerPhotoAsset(
          tigerId: tid,
          commonName: record['common_name']?.toString() ?? _tiger['name']?.toString(),
          dbPath: _tiger['image']?.toString(),
        );
        setState(() {
          _tiger['medical_notes'] = record['medical_notes'] ?? '';
          _tiger['health_status'] = record['health_status'] ?? 'HEALTHY';
          _tiger['is_vaccinated'] = record['is_vaccinated'] == 1;
          _tiger['notes'] = record['notes'] ?? _tiger['notes'];
          _tiger['status'] = record['status'] ?? _tiger['status'];
          _tiger['gender'] = record['sex'] == 'MALE'
              ? 'Male'
              : record['sex'] == 'FEMALE'
                  ? 'Female'
                  : 'Unknown';
          _tiger['name'] = record['common_name'] ?? _tiger['name'];
          if (resolvedImg != null && resolvedImg.isNotEmpty) {
            _tiger['image'] = resolvedImg;
          }
        });
      }
    } catch (e) {
      debugPrint('[TigerDetail] Error loading full tiger record: $e');
    }
  }

  String _tr(String en, String mr) => DashboardScreen.tr(en, mr);
  String _tv(String val) => TigerRegistryPage.translateValue(val);

  Widget _buildImage(String path) {
    final cleanPath = path.trim();
    if (cleanPath.isEmpty) return _fallbackDetailImage();

    if (cleanPath.startsWith('assets/')) {
      return Image.asset(
        cleanPath,
        height: 320,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => _fallbackDetailImage(),
      );
    }
    if (cleanPath.startsWith('http://') || cleanPath.startsWith('https://')) {
      return Image.network(
        cleanPath,
        height: 320,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => _fallbackDetailImage(),
      );
    }
    try {
      final file = File(cleanPath);
      if (file.existsSync()) {
        return Image.file(
          file,
          height: 320,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => _fallbackDetailImage(),
        );
      }
    } catch (_) {}

    return _fallbackDetailImage();
  }

  Widget _fallbackDetailImage() {
    return Container(
      height: 320,
      width: double.infinity,
      color: Colors.black.withValues(alpha: 0.6),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.pets_rounded,
              size: 64,
              color: gold.withValues(alpha: 0.8),
            ),
            const SizedBox(height: 10),
            Text(
              'NO REFERENCE PHOTO REGISTERED',
              style: TextStyle(
                color: goldLight.withValues(alpha: 0.7),
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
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
        padding: const EdgeInsets.symmetric(vertical: 8),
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
                color: goldLight,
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
      padding: const EdgeInsets.symmetric(vertical: 12),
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
                color: goldLight,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openEditDialog() {
    final tid = _tiger['id']?.toString() ?? '';
    final nameCtrl = TextEditingController(text: _tiger['name']?.toString() ?? '');
    final notesCtrl = TextEditingController(
      text: _tiger['notes']?.toString() == 'No notes recorded.'
          ? ''
          : (_tiger['notes']?.toString() ?? ''),
    );
    final medCtrl = TextEditingController(
      text: _tiger['medical_notes']?.toString() ?? '',
    );
    String sex = (_tiger['gender']?.toString().toUpperCase() == 'FEMALE')
        ? 'FEMALE'
        : 'MALE';
    String status = _tiger['status']?.toString().toUpperCase() ?? 'ACTIVE';
    String health = _tiger['health_status']?.toString().toUpperCase() ?? 'HEALTHY';
    bool isVaccinated = _tiger['is_vaccinated'] == true;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (dialogCtx, setSheetState) {
            return Container(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 24,
                bottom: MediaQuery.of(dialogCtx).viewInsets.bottom + 24,
              ),
              decoration: const BoxDecoration(
                color: Color(0xFF141A15),
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(
                  top: BorderSide(color: gold, width: 1.5),
                ),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _tr('Edit Tiger Profile', 'वाघाची प्रोफाइल संपादित करा'),
                          style: const TextStyle(
                            color: goldLight,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: mutedGrey),
                          onPressed: () => Navigator.of(sheetCtx).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Tiger ID (read-only)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: gold.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        'Tiger ID: $tid',
                        style: const TextStyle(
                          color: gold,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Common Name
                    TextField(
                      controller: nameCtrl,
                      style: const TextStyle(color: white),
                      decoration: InputDecoration(
                        labelText: _tr('Common Name / Call Sign', 'नाव / कॉल साइन'),
                        labelStyle: const TextStyle(color: mutedGrey),
                        filled: true,
                        fillColor: Colors.black.withValues(alpha: 0.3),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: gold.withValues(alpha: 0.4)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Sex Dropdown
                    DropdownButtonFormField<String>(
                      initialValue: sex,
                      dropdownColor: deepGreen,
                      style: const TextStyle(color: white, fontWeight: FontWeight.w700),
                      decoration: InputDecoration(
                        labelText: _tr('Sex', 'लिंग'),
                        labelStyle: const TextStyle(color: mutedGrey),
                        filled: true,
                        fillColor: Colors.black.withValues(alpha: 0.3),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'MALE', child: Text('Male')),
                        DropdownMenuItem(value: 'FEMALE', child: Text('Female')),
                        DropdownMenuItem(value: 'UNKNOWN', child: Text('Unknown')),
                      ],
                      onChanged: (v) {
                        if (v != null) setSheetState(() => sex = v);
                      },
                    ),
                    const SizedBox(height: 14),

                    // Status Dropdown
                    DropdownButtonFormField<String>(
                      initialValue: ['ACTIVE', 'INACTIVE', 'UNDER OBSERVATION'].contains(status)
                          ? status
                          : 'ACTIVE',
                      dropdownColor: deepGreen,
                      style: const TextStyle(color: white, fontWeight: FontWeight.w700),
                      decoration: InputDecoration(
                        labelText: _tr('Status', 'स्थिती'),
                        labelStyle: const TextStyle(color: mutedGrey),
                        filled: true,
                        fillColor: Colors.black.withValues(alpha: 0.3),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'ACTIVE', child: Text('Active')),
                        DropdownMenuItem(value: 'INACTIVE', child: Text('Inactive')),
                        DropdownMenuItem(
                          value: 'UNDER OBSERVATION',
                          child: Text('Under Observation'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setSheetState(() => status = v);
                      },
                    ),
                    const SizedBox(height: 14),

                    // Notes
                    TextField(
                      controller: notesCtrl,
                      maxLines: 2,
                      style: const TextStyle(color: white),
                      decoration: InputDecoration(
                        labelText: _tr('Territory / Identification Notes', 'परिसर / ओळख नोंदी'),
                        labelStyle: const TextStyle(color: mutedGrey),
                        filled: true,
                        fillColor: Colors.black.withValues(alpha: 0.3),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: gold,
                        foregroundColor: deepGreen,
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () async {
                        try {
                          await DatabaseService.updateTigerMasterRecord(
                            tigerId: tid,
                            commonName: nameCtrl.text.trim(),
                            sex: sex,
                            status: status,
                            healthStatus: health,
                            isVaccinated: isVaccinated,
                            medicalNotes: medCtrl.text.trim(),
                            notes: notesCtrl.text.trim(),
                          );
                          if (!mounted) return;
                          setState(() {
                            _tiger['name'] = nameCtrl.text.trim();
                            _tiger['gender'] = sex == 'MALE'
                                ? 'Male'
                                : sex == 'FEMALE'
                                    ? 'Female'
                                    : 'Unknown';
                            _tiger['status'] = status;
                            _tiger['notes'] = notesCtrl.text.trim();
                          });
                          widget.onTigerUpdated?.call(_tiger);
                          if (sheetCtx.mounted) {
                            Navigator.of(sheetCtx).pop();
                          }
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: deepGreen,
                              content: Text(
                                _tr(
                                  'Tiger profile updated successfully.',
                                  'वाघाची प्रोफाइल यशस्वीरित्या अपडेट केली.',
                                ),
                              ),
                            ),
                          );
                        } catch (e) {
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: Colors.red.shade900,
                              content: Text('Failed to update: $e'),
                            ),
                          );
                        }
                      },
                      child: Text(
                        _tr('SAVE PROFILE CHANGES', 'बदल जतन करा'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: DashboardScreen.isMarathiNotifier,
      builder: (context, isMarathi, _) {
        final id = _tiger['id'].toString();
        final name = _tv(_tiger['name'].toString());
        final gender = _tv(_tiger['gender'].toString());
        final stage = _tv(_tiger['status'].toString());
        final territory = _tv(_tiger['territory'].toString());
        final status = _tiger['profileStatus']?.toString() ?? _tiger['status'].toString();
        final image = _tiger['image']?.toString() ?? '';

        final biometrics = _tv(_tiger['biometrics']?.toString() ?? '0');
        final vectorDimensions = _tv(_tiger['vectorDimensions']?.toString() ?? '—');
        final flankCoverage = _tv(_tiger['flankCoverage']?.toString() ?? 'Not recorded');
        final sampleTerritory = _tv(_tiger['sampleTerritory']?.toString() ?? territory);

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
                  size: 26,
                ),
                onPressed: () => Navigator.of(context).pop(),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black.withValues(alpha: 0.5),
                ),
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12.0),
                child: IconButton(
                  tooltip: _tr('Edit Record', 'नोंद संपादित करा'),
                  icon: const Icon(Icons.edit_rounded, color: gold),
                  onPressed: _openEditDialog,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.5),
                  ),
                ),
              ),
            ],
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
                padding: const EdgeInsets.only(bottom: 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildImage(image),
                    const SizedBox(height: 40),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: gold.withValues(alpha: 0.8),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: gold.withValues(alpha: 0.15),
                              blurRadius: 20,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(28),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                            child: Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.5),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: gold.withValues(alpha: 0.2),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: gold.withValues(alpha: 0.5),
                                          ),
                                        ),
                                        child: Text(
                                          id,
                                          style: const TextStyle(
                                            color: gold,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 1,
                                          ),
                                        ),
                                      ),
                                      OutlinedButton.icon(
                                        onPressed: _openEditDialog,
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 16,
                                          color: goldLight,
                                        ),
                                        label: Text(
                                          _tr('EDIT', 'संपादित करा'),
                                          style: const TextStyle(
                                            color: goldLight,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          side: BorderSide(
                                            color: gold.withValues(alpha: 0.5),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    name,
                                    style: const TextStyle(
                                      color: white,
                                      fontSize: 34,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -1,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '$gender  •  $stage  •  $territory',
                                    style: const TextStyle(
                                      color: mutedGrey,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  Row(
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: const BoxDecoration(
                                          color: Colors.greenAccent,
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.greenAccent,
                                              blurRadius: 6,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        _tr(
                                          status.toUpperCase(),
                                          'नोंदणीकृत प्रोफाइल',
                                        ),
                                        style: const TextStyle(
                                          color: white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 1,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 24),
                                  Divider(
                                    color: gold.withValues(alpha: 0.2),
                                    thickness: 1,
                                  ),
                                  const SizedBox(height: 8),
                                  _buildDetailRow(
                                    _tr(
                                      'Biometric embeddings',
                                      'बायोमेट्रिक एम्बेडिंग्स',
                                    ),
                                    biometrics,
                                  ),
                                  _buildDetailRow(
                                    _tr(
                                      'Vector dimensions',
                                      'व्हेक्टर परिमाणे',
                                    ),
                                    vectorDimensions,
                                  ),
                                  _buildDetailRow(
                                    _tr('Flank coverage', 'बाजू कव्हरेज'),
                                    flankCoverage,
                                  ),
                                  _buildDetailRow(
                                    _tr(
                                      'Last verified location',
                                      'शेवटचे पडताळलेले ठिकाण',
                                    ),
                                    sampleTerritory,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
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
}
