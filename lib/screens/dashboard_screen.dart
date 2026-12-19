
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'tiger_registry_page.dart';
import 'sightings_ledger_page.dart';
import 'encounter_screen.dart';
import 'profile_screen.dart';
import 'field_sync_page.dart';
import '../services/database_service.dart';
import '../services/tflite_service.dart';

class DashboardScreen extends StatefulWidget {
  final String userEmail;
  final String userName;

  static final ValueNotifier<bool> isMarathiNotifier = ValueNotifier<bool>(
    false,
  );

  static String tr(String en, String mr) => isMarathiNotifier.value ? mr : en;

  final int initialIndex;
  final XFile? initialPhoto;

  const DashboardScreen({
    super.key,
    this.userEmail = '',
    this.userName = '',
    this.initialIndex = 0,
    this.initialPhoto,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const Color deepGreen = Color(0xFF162A20);
  static const Color gold = Color(0xFFE2B653);
  static const Color goldLight = Color(0xFFF9DFA5);
  static const Color mutedGrey = Color(0xFFA3A39B);

  final ImagePicker _imagePicker = ImagePicker();
  final List<XFile> _photos = [];
  int _selectedIndex = 0;
  int _selectedImportSource = 0;
  bool _isCapturing = false;
  bool _isImporting = false;
  bool _isProcessingEncounter = false;
  XFile? _activeEncounterPhoto;
  Map<String, dynamic>? _activeEncounterResult;
  List<Map<String, dynamic>> _cameraStations = const [];
  String? _selectedStationId;
  String _selectedModality = 'RGB_DAY';
  final Set<String> _savedEncounterKeys = <String>{};

  String _tr(String en, String mr) => DashboardScreen.tr(en, mr);

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    _loadCameraStations();
    _handleInitialPhotoOrRecovery();
  }

  Future<void> _handleInitialPhotoOrRecovery() async {
    // 1. If an initialPhoto was passed directly from SplashScreen / recovered intent:
    if (widget.initialPhoto != null) {
      final photo = widget.initialPhoto!;
      if (!mounted) return;
      setState(() {
        _photos.insert(0, photo);
        _activeEncounterPhoto = photo;
        _activeEncounterResult = null;
        _selectedIndex = 1;
      });
      await _processEncounterPhoto(photo);
      return;
    }

    // 2. Also check retrieveLostData directly in case Android resumed directly into Dashboard
    try {
      final lostData = await _imagePicker.retrieveLostData();
      if (!lostData.isEmpty && mounted) {
        final recovered = lostData.file ??
            (lostData.files != null && lostData.files!.isNotEmpty
                ? lostData.files!.first
                : null);
        if (recovered != null) {
          debugPrint('[Encounter] Found lost data in Dashboard: ${recovered.path}');
          setState(() {
            _photos.insert(0, recovered);
            _activeEncounterPhoto = recovered;
            _activeEncounterResult = null;
            _selectedIndex = 1;
          });
          await _processEncounterPhoto(recovered);
        }
      }
    } catch (e) {
      debugPrint('[Encounter] Error checking retrieveLostData in Dashboard: $e');
    }
  }

  Future<void> _loadCameraStations() async {
    try {
      final stations = await DatabaseService.getCameraStations();
      if (!mounted) return;
      setState(() => _cameraStations = stations);
      debugPrint('[Encounter] Loaded ${stations.length} camera stations.');
    } catch (error) {
      debugPrint('[Encounter] Could not load camera stations: $error');
    }
  }

  void _toggleLanguage() {
    DashboardScreen.isMarathiNotifier.value =
        !DashboardScreen.isMarathiNotifier.value;
    setState(() {});
    _showMessage(
      DashboardScreen.isMarathiNotifier.value
          ? 'भाषा मराठीत बदलली आहे.'
          : 'Language changed to English.',
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: deepGreen,
          content: Text(message, style: const TextStyle(color: Colors.white)),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _selectPage(int index) {
    if (index < 0 || index > 4) return; // Updated range for 5 tabs (0-4)
    setState(() => _selectedIndex = index);
    if (index == 2) {
      TigerRegistryPage.reloadRecords();
    } else if (index == 3) {
      SightingsLedgerPage.reloadRecords();
    } else if (index == 4) {
      FieldSyncPage.reloadRecords();
    }
  }

  Future<void> _openEncounterCapture() async {
    if (mounted) setState(() => _selectedIndex = 1);
    await _capturePhoto();
  }

  Future<void> _capturePhoto() async {
    if (_isCapturing) return;
    setState(() => _isCapturing = true);
    try {
      final XFile? photo = await _imagePicker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.rear,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 88,
      );
      if (!mounted) return;
      if (photo != null) {
        setState(() {
          _photos.insert(0, photo);
          _activeEncounterPhoto = photo;
          _activeEncounterResult = null;
          _selectedIndex = 1;
        });
        await _processEncounterPhoto(photo);
      }
    } catch (e) {
      debugPrint('[Encounter] Error capturing photo: $e');
      _showMessage(
        _tr(
          'Could not open camera. Check camera permissions.',
          'कॅमेरा उघडता आला नाही. परवानगी तपासा.',
        ),
      );
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  Future<void> _importFromSdCard() async {
    if (_isImporting) return;
    setState(() => _isImporting = true);
    try {
      List<XFile> selected = const [];
      try {
        selected = await _imagePicker.pickMultiImage(
          maxWidth: 1920,
          maxHeight: 1920,
          imageQuality: 88,
        );
      } catch (multiEx) {
        debugPrint('[Encounter] pickMultiImage failed, trying single image: $multiEx');
        final single = await _imagePicker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 1920,
          maxHeight: 1920,
          imageQuality: 88,
        );
        if (single != null) selected = [single];
      }

      if (!mounted) return;
      if (selected.isNotEmpty) {
        setState(() {
          _photos.insertAll(0, selected.reversed);
          _activeEncounterPhoto = selected.first;
          _activeEncounterResult = null;
          _selectedIndex = 1;
        });
        await _processEncounterPhoto(selected.first);
      }
    } catch (e) {
      debugPrint('[Encounter] Error importing SD card photos: $e');
      _showMessage(
        _tr(
          'Unable to import photos from SD card.',
          'SD कार्डमधून फोटो आयात करण्यात अक्षम.',
        ),
      );
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  Future<void> _importFromGallery() async {
    if (_isImporting) return;
    setState(() => _isImporting = true);
    try {
      List<XFile> selected = const [];
      try {
        selected = await _imagePicker.pickMultiImage(
          maxWidth: 1920,
          maxHeight: 1920,
          imageQuality: 88,
        );
      } catch (multiEx) {
        debugPrint('[Encounter] pickMultiImage failed, trying single image: $multiEx');
        final single = await _imagePicker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 1920,
          maxHeight: 1920,
          imageQuality: 88,
        );
        if (single != null) selected = [single];
      }

      if (!mounted) return;
      if (selected.isNotEmpty) {
        setState(() {
          _photos.insertAll(0, selected.reversed);
          _activeEncounterPhoto = selected.first;
          _activeEncounterResult = null;
          _selectedIndex = 1;
        });
        await _processEncounterPhoto(selected.first);
      }
    } catch (e) {
      debugPrint('[Encounter] Error importing gallery photos: $e');
      _showMessage(
        _tr(
          'Unable to import photos from gallery.',
          'गॅलरीमधून फोटो आयात करण्यात अक्षम.',
        ),
      );
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  Future<void> _processEncounterPhoto(XFile photo) async {
    if (mounted) setState(() => _isProcessingEncounter = true);
    try {
      if (!TfliteService.isReady) {
        await TfliteService.loadModels();
      }
      final result = await TfliteService.processEncounterPhoto(
        photo,
        modality: _selectedModality,
      );
      if (!mounted) return;
      setState(() => _activeEncounterResult = result);
      if (result['error'] != null) {
        _showMessage('${result['status']}: ${result['error']}');
      } else {
        _showMessage(
          result['detected'] == true
              ? _tr(
                  'On-device model inference completed.',
                  'डिव्हाइसवरील मॉडेल विश्लेषण पूर्ण झाले.',
                )
              : _tr(
                  'No tiger detected in this image.',
                  'या प्रतिमेत वाघ आढळला नाही.',
                ),
        );
      }
    } catch (error) {
      debugPrint('Encounter inference failed: $error');
      if (!mounted) return;
      setState(() {
        _activeEncounterResult = {
          'status': 'Inference failed: $error',
          'error': error.toString(),
          'error_stage': 'model loading or encounter processing',
          'detected': false,
          'tiger_id': null,
          'common_name': null,
        };
      });
      _showMessage(
        _tr(
          'Model inference failed. See the debug console for details.',
          'मॉडेल विश्लेषण अयशस्वी. तपशीलांसाठी डिबग कन्सोल पहा.',
        ),
      );
    } finally {
      if (mounted) setState(() => _isProcessingEncounter = false);
    }
  }

  void _openDrawer() {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close navigation menu',
      barrierColor: Colors.black87,
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return Align(
          alignment: Alignment.centerLeft,
          child: Material(
            color: const Color(0xFF101411),
            child: SafeArea(
              child: SizedBox(
                width: MediaQuery.of(dialogContext).size.width * .82,
                height: double.infinity,
                child: _buildDrawer(),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        return SlideTransition(
          position: Tween<Offset>(begin: const Offset(-1, 0), end: Offset.zero)
              .animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
              ),
          child: child,
        );
      },
    );
  }

  Widget _brandIcon({double size = 48}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: deepGreen,
        borderRadius: BorderRadius.circular(size * .28),
        border: Border.all(color: gold.withValues(alpha: 0.3), width: 1),
      ),
      child: Icon(Icons.pets_rounded, color: gold, size: size * .55),
    );
  }

  Widget _buildDrawer() {
    return ValueListenableBuilder<bool>(
      valueListenable: DashboardScreen.isMarathiNotifier,
      builder: (context, isMarathi, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 22, 14, 22),
              decoration: const BoxDecoration(
                color: deepGreen,
                borderRadius: BorderRadius.only(
                  bottomRight: Radius.circular(26),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _brandIcon(),
                      const Spacer(),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close, color: Colors.white),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'WILDCARD',
                    style: TextStyle(
                      color: gold,
                      fontSize: 23,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _tr('RANGER FIELD COMPANION', 'रेंजर फिल्ड साथीदार'),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            _drawerItem(Icons.dashboard_rounded, _tr('Overview', 'आढावा'), 0),
            _drawerItem(
              Icons.radar_rounded,
              _tr('Encounters', 'सामना (Encounters)'),
              1,
            ),
            _drawerItem(
              Icons.pets_rounded,
              _tr('Tiger Registry', 'वाघांची नोंदणी'),
              2,
            ),
            _drawerItem(
              Icons.menu_book_rounded,
              _tr('Sightings Ledger', 'निरीक्षण खातेवही'),
              3,
            ),
            _drawerItem(
              Icons.cloud_sync_rounded,
              _tr('Field Sync', 'फिल्ड सिंक'),
              4,
            ),
          ],
        );
      },
    );
  }

  Widget _drawerItem(IconData icon, String title, int index) {
    final bool selected = _selectedIndex == index;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: ListTile(
        selected: selected,
        selectedTileColor: gold.withValues(alpha: .15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: Icon(icon, color: selected ? gold : mutedGrey),
        title: Text(
          title,
          style: TextStyle(
            color: selected ? Colors.white : mutedGrey,
            fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
          ),
        ),
        onTap: () {
          Navigator.of(context).pop();
          _selectPage(index);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: DashboardScreen.isMarathiNotifier,
      builder: (context, isMarathi, _) {
        return Scaffold(
          backgroundColor: Colors.black,
          extendBodyBehindAppBar: true,
          extendBody: true,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            toolbarHeight: 82,
            leadingWidth: 58,
            leading: IconButton(
              tooltip: _tr('Open menu', 'मेनू उघडा'),
              onPressed: _openDrawer,
              icon: const Icon(Icons.menu_rounded, color: goldLight, size: 30),
            ),
            titleSpacing: 0,
            title: Row(
              children: [
                _brandIcon(size: 40),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'WILDCARD',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: goldLight,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              // ── World / Language Toggle Icon ──
              IconButton(
                tooltip: _tr('Switch to Marathi', 'इंग्रजीमध्ये बदला'),
                onPressed: _toggleLanguage,
                icon: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: gold.withValues(alpha: 0.6),
                      width: 1.5,
                    ),
                    color: Colors.black.withValues(alpha: 0.4),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.language_rounded,
                        color: goldLight,
                        size: 18,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isMarathi ? 'मर' : 'EN',
                        style: const TextStyle(
                          color: goldLight,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ── Profile Icon ──
              Padding(
                padding: const EdgeInsets.only(right: 12.0),
                child: IconButton(
                  tooltip: _tr('Profile', 'प्रोफाइल'),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ProfileScreen(
                          email: widget.userEmail,
                          fullName: widget.userName,
                        ),
                      ),
                    );
                  },
                  icon: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: gold.withValues(alpha: 0.6),
                        width: 1.5,
                      ),
                      color: Colors.black.withValues(alpha: 0.4),
                    ),
                    child: const Icon(
                      Icons.person_outline_rounded,
                      color: goldLight,
                      size: 20,
                    ),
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
              Container(color: Colors.black.withValues(alpha: 0.2)),
              SafeArea(
                bottom: false,
                top: false,
                child: IndexedStack(
                  index: _selectedIndex,
                  children: [
                    _buildOverview(),
                    _buildEncounters(),
                    _buildRegistry(),
                    _buildSightingsLedger(),
                    const FieldSyncPage(), // 5th Tab
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: _buildCustomGlassBottomBar(),
        );
      },
    );
  }

  Widget _buildCustomGlassBottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
      color: Colors.transparent,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            height: 78,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: deepGreen.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: gold.withValues(alpha: 0.35),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.4),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _navItem(
                  Icons.home_outlined,
                  Icons.home_rounded,
                  _tr('Home', 'मुख्य'),
                  0,
                ),
                _navItem(
                  Icons.center_focus_strong_outlined,
                  Icons.center_focus_strong_rounded,
                  _tr('Bio', 'बायो'),
                  1,
                ),
                _navItem(
                  Icons.pets_outlined,
                  Icons.pets_rounded,
                  _tr('Registry', 'नोंदणी'),
                  2,
                ),
                _navItem(
                  Icons.menu_book_outlined,
                  Icons.menu_book_rounded,
                  _tr('Sightings', 'निरीक्षण'),
                  3,
                ),
                _navItem(
                  Icons.cloud_sync_outlined,
                  Icons.cloud_sync_rounded,
                  _tr('Field Sync', 'सिंक'),
                  4,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _navItem(
    IconData icon,
    IconData selectedIcon,
    String label,
    int index,
  ) {
    final isSelected = _selectedIndex == index;

    return GestureDetector(
      onTap: () => _selectPage(index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(
          horizontal: isSelected ? 12 : 8,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: isSelected ? gold.withValues(alpha: 0.25) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: isSelected
              ? Border.all(color: gold.withValues(alpha: 0.5), width: 1)
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isSelected ? selectedIcon : icon,
              color: isSelected ? goldLight : mutedGrey,
              size: 20,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isSelected ? goldLight : mutedGrey,
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverview() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.sizeOf(context).width;
        final screenHeight = MediaQuery.sizeOf(context).height;
        final horizontalPadding = screenWidth < 380 ? 16.0 : 22.0;

        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: screenHeight),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                120,
                horizontalPadding,
                110,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeroCard(),
                  const SizedBox(height: 28),
                  _buildCaptureCard(),
                  const SizedBox(height: 20),
                  _buildImportToggle(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeroCard() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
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
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/tiger.jpeg',
                fit: BoxFit.cover,
                alignment: Alignment.center,
                errorBuilder: (context, error, stackTrace) =>
                    Container(color: deepGreen),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.4),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.8),
                    ],
                    stops: const [0.0, 0.4, 1.0],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildPill(
                        Icons.shield_outlined,
                        _tr('RANGER COMMAND', 'रेंजर कमांड'),
                        true,
                      ),
                      _buildPill(
                        Icons.circle,
                        _tr('Active', 'सक्रिय'),
                        false,
                        iconColor: Colors.greenAccent,
                      ),
                    ],
                  ),
                  const SizedBox(height: 140),
                  Text(
                    _tr(
                      'Every track tells\na story.',
                      'प्रत्येक पाऊलखुणा\nएक कथा सांगतात.',
                    ),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      height: 1.1,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _tr(
                      'Your field intelligence, ready when you are.',
                      'तुमची फिल्ड माहिती, तुमच्या सेवेत सदैव तयार.',
                    ),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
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

  Widget _buildCaptureCard() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: gold.withValues(alpha: 0.4), width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildPill(
                Icons.add_a_photo_outlined,
                _tr('FIELD LOGGING', 'फिल्ड लॉगिंग'),
                false,
              ),
              const SizedBox(height: 16),
              Text(
                _tr('Capture Image', 'फोटो काढा'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -.5,
                ),
              ),
              const SizedBox(height: 24),
              _buildTacticalCameraButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTacticalCameraButton() {
    return InkWell(
      onTap: _isCapturing ? null : _openEncounterCapture,
      borderRadius: BorderRadius.circular(8),
      child: CustomPaint(
        painter: CornerBracketPainter(
          color: gold,
          strokeWidth: 3.5,
          length: 12,
        ),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(
            color: const Color(0xFF323B2F),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.camera_alt_rounded, size: 24, color: gold),
              const SizedBox(width: 12),
              Text(
                _isCapturing
                    ? _tr('OPENING...', 'उघडत आहे...')
                    : _tr('OPEN CAMERA', 'कॅमेरा उघडा'),
                style: const TextStyle(
                  color: gold,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImportToggle() {
    return Row(
      children: [
        Expanded(
          child: _buildGlassButton(
            _tr('Import SD Card', 'SD कार्ड आयात'),
            Icons.sd_storage_rounded,
            0,
            _importFromSdCard,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildGlassButton(
            _tr('Import Gallery', 'गॅलरी आयात'),
            Icons.photo_library_rounded,
            1,
            _importFromGallery,
          ),
        ),
      ],
    );
  }

  Widget _buildGlassButton(
    String title,
    IconData icon,
    int index,
    VoidCallback onTap,
  ) {
    final isSelected = _selectedImportSource == index;

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: InkWell(
          onTap: () {
            setState(() => _selectedImportSource = index);
            onTap();
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: isSelected
                  ? gold.withValues(alpha: 0.2)
                  : Colors.black.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected ? gold : gold.withValues(alpha: 0.3),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: isSelected ? gold : Colors.white),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: TextStyle(
                    color: isSelected ? gold : Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPill(
    IconData icon,
    String text,
    bool isOutlined, {
    Color iconColor = gold,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isOutlined
            ? Colors.black.withValues(alpha: 0.4)
            : Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isOutlined ? gold.withValues(alpha: 0.6) : Colors.transparent,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: iconColor, size: 14),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEncounters() => EncounterScreen(
    photo: _activeEncounterPhoto,
    inferenceResult: _activeEncounterResult,
    isCapturing: _isCapturing,
    isProcessing: _isProcessingEncounter,
    cameraStations: _cameraStations,
    stationId: _selectedStationId,
    modality: _selectedModality,
    onStationChanged: (stationId) {
      setState(() => _selectedStationId = stationId);
    },
    onModalityChanged: (modality) {
      setState(() => _selectedModality = modality);
      final photo = _activeEncounterPhoto;
      if (photo != null && !_isProcessingEncounter) {
        _processEncounterPhoto(photo);
      }
    },
    onCapture: _capturePhoto,
    onImport: _importFromGallery,
    onImportGallery: _importFromGallery,
    onImportSdCard: _importFromSdCard,
    onEncounterResultUpdated: (updatedResult) {
      setState(() => _activeEncounterResult = updatedResult);
    },
    onSaveSighting: () => _saveEncounter(isIncident: false),
    onLogIncident: () => _saveEncounter(isIncident: true),
    onViewProfile: () => _selectPage(2),
    onBack: () => _selectPage(0),
  );

  Future<void> _saveEncounter({required bool isIncident}) async {
    final photo = _activeEncounterPhoto;
    if (photo == null) {
      _showMessage(
        _tr(
          'Capture or select a tiger image first.',
          'प्रथम वाघाचा फोटो काढा किंवा निवडा.',
        ),
      );
      return;
    }
    if (_isProcessingEncounter || _activeEncounterResult == null) {
      _showMessage(
        _tr(
          'Wait for model inference to finish before saving.',
          'जतन करण्यापूर्वी मॉडेल विश्लेषण पूर्ण होऊ द्या.',
        ),
      );
      return;
    }
    if (_activeEncounterResult!['error'] != null) {
      _showMessage(
        _tr(
          'Cannot save an encounter after inference failed.',
          'विश्लेषण अयशस्वी झाल्यानंतर सामना जतन करू शकत नाही.',
        ),
      );
      return;
    }
    if (_activeEncounterResult!['detected'] != true) {
      _showMessage(
        _tr(
          'Cannot save a tiger sighting when no tiger was detected.',
          'वाघ आढळला नसताना वाघाचे निरीक्षण जतन करता येत नाही.',
        ),
      );
      return;
    }
    final stationId = _selectedStationId;
    if (stationId == null ||
        !_cameraStations.any((station) => station['station_id'] == stationId)) {
      _showMessage(
        _tr(
          'Select a valid camera station before saving.',
          'जतन करण्यापूर्वी वैध कॅमेरा स्टेशन निवडा.',
        ),
      );
      return;
    }

    final key = '${photo.path}|${isIncident ? 'incident' : 'sighting'}';
    if (_savedEncounterKeys.contains(key)) {
      _showMessage(
        _tr(
          'Already in the sightings ledger.',
          'निरीक्षण खातेवहीमध्ये आधीच नोंदवले आहे.',
        ),
      );
      _selectPage(3);
      return;
    }

    try {
      final result = _activeEncounterResult!;
      final identitySimilarity =
          (result['identity_similarity'] as num?)?.toDouble() ?? 0;
      final isVerifiedMatch =
          result['detected'] == true &&
          result['matched'] == true &&
          identitySimilarity >= DatabaseService.reidMatchThreshold &&
          result['tiger_id'] is String &&
          result['common_name'] is String;
      final imageFilename = photo.name;
      if (imageFilename.isEmpty || imageFilename.length > 256) {
        throw StateError('Image filename must contain 1 to 256 characters.');
      }
      final rawFlank = (result['flank'] as String?)?.toUpperCase();
      final flankDetected = (rawFlank == 'LEFT' || rawFlank == 'RIGHT')
          ? rawFlank
          : 'UNKNOWN';
      final confidenceScore = ((result['identity_similarity'] as num?)?.toDouble() ??
              (result['confidence'] as num?)?.toDouble() ??
              0.0)
          .clamp(0.0, 1.0);

      final sightingId = await DatabaseService.insertSighting({
        'tiger_id': isVerifiedMatch ? result['tiger_id'] : null,
        'station_id': stationId,
        'image_filename': imageFilename,
        'sighting_timestamp': DateTime.now().toIso8601String(),
        'flank_detected': flankDetected,
        'confidence_score': confidenceScore,
        'verified_flag': isVerifiedMatch ? 1 : 0,
        'sync_status': 'LOCAL',
        'suggested_tiger_id': isVerifiedMatch
            ? null
            : (result['candidate_tiger_id'] as String?),
        'notes': isVerifiedMatch
            ? (result['notes'] as String? ?? 'Verified catalog match')
            : 'Unregistered individual',
      });
      final written = (await DatabaseService.getAllSightings()).any(
        (row) => row['sighting_id'] == sightingId,
      );
      if (!written) {
        throw StateError(
          'SQLite insert returned id $sightingId, but the sighting could not be read back.',
        );
      }

      _savedEncounterKeys.add(key);
      await SightingsLedgerPage.reloadRecords();
      await FieldSyncPage.reloadRecords();
     if (!mounted) return;
      _showMessage(
        isIncident
            ? _tr(
                'Encounter saved to local SQLite.',
                'सामना स्थानिक SQLite मध्ये जतन केला.',
              )
            : _tr(
                'Sighting saved to local SQLite.',
                'निरीक्षण स्थानिक SQLite मध्ये जतन केले.',
              ),
      );
      _selectPage(3);
    } catch (error, stackTrace) {
      debugPrint('[Encounter] SQLite sighting write failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      _showMessage(
        _tr(
          'Could not save sighting to SQLite. See the debug console.',
          'SQLite मध्ये निरीक्षण जतन झाले नाही. डिबग कन्सोल पहा.',
        ),
      );
    }
  }

  Widget _buildRegistry() => const TigerRegistryPage();
  Widget _buildSightingsLedger() => const SightingsLedgerPage();
}

class CornerBracketPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double length;

  CornerBracketPainter({
    required this.color,
    this.strokeWidth = 3.0,
    this.length = 12.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.miter
      ..strokeCap = StrokeCap.square;

    canvas.drawPath(
      Path()
        ..moveTo(0, length)
        ..lineTo(0, 0)
        ..lineTo(length, 0),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(size.width - length, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, length),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(size.width, size.height - length)
        ..lineTo(size.width, size.height)
        ..lineTo(size.width - length, size.height),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(length, size.height)
        ..lineTo(0, size.height)
        ..lineTo(0, size.height - length),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
