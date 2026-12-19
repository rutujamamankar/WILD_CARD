
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/database_service.dart';
import '../widgets/tiger_reference_image.dart';
import 'dashboard_screen.dart';
import 'tiger_registration_dialog.dart';
import 'tiger_registry_page.dart';

class EncounterScreen extends StatefulWidget {
  const EncounterScreen({
    super.key,
    required this.photo,
    required this.inferenceResult,
    required this.isCapturing,
    required this.isProcessing,
    required this.cameraStations,
    required this.stationId,
    required this.modality,
    required this.onStationChanged,
    required this.onModalityChanged,
    required this.onCapture,
    required this.onImport,
    this.onImportGallery,
    this.onImportSdCard,
    this.onEncounterResultUpdated,
    required this.onSaveSighting,
    required this.onLogIncident,
    required this.onViewProfile,
    required this.onBack,
  });

  final XFile? photo;
  final Map<String, dynamic>? inferenceResult;
  final bool isCapturing;
  final bool isProcessing;
  final List<Map<String, dynamic>> cameraStations;
  final String? stationId;
  final String modality;
  final ValueChanged<String?> onStationChanged;
  final ValueChanged<String> onModalityChanged;
  final VoidCallback onCapture;
  final VoidCallback onImport;
  final VoidCallback? onImportGallery;
  final VoidCallback? onImportSdCard;
  final ValueChanged<Map<String, dynamic>>? onEncounterResultUpdated;
  final VoidCallback onSaveSighting;
  final VoidCallback onLogIncident;
  final VoidCallback onViewProfile;
  final VoidCallback onBack;

  @override
  State<EncounterScreen> createState() => _EncounterScreenState();
}

class _EncounterScreenState extends State<EncounterScreen> {
  static const Color white = Color(0xFFFFFFFF);
  static const Color deepGreen = Color(0xFF162A20);
  static const Color gold = Color(0xFFE2B653);
  static const Color goldLight = Color(0xFFF9DFA5);
  static const Color mutedGrey = Color(0xFFA3A39B);
  static const Color alertOrange = Color(0xFFE6A817);

  bool _isEditingRecord = false;
  
  // Edit form controllers & states
  late TextEditingController _nameController;
  late TextEditingController _clinicalNotesController;
  late TextEditingController _territoryNotesController;
  late String _selectedSex;
  late String _selectedStatus;
  late String _selectedHealth;
  late bool _currentVaccinationStatus;

  @override
  void initState() {
    super.initState();
    _initFormFields();
  }

  @override
  void didUpdateWidget(covariant EncounterScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.inferenceResult != widget.inferenceResult) {
      _initFormFields();
    }
  }

  void _initFormFields() {
    final result = widget.inferenceResult;
    final rawName = result?['common_name']?.toString() ??
        result?['candidate_common_name']?.toString() ??
        '';
    final name = (rawName == 'Unknown Candidate' ||
            rawName == 'अज्ञात उमेदवार' ||
            rawName == 'Unidentified Tiger' ||
            rawName == 'अनोळखी वाघ' ||
            rawName == 'No tiger detected')
        ? ''
        : rawName;
    final sex = result?['tiger_sex']?.toString() ??
        result?['sex']?.toString() ??
        'MALE';
    final status = result?['tiger_status']?.toString() ??
        result?['status']?.toString() ??
        'ACTIVE';
    final health = result?['health_status']?.toString() ??
        result?['health_condition']?.toString() ??
        'HEALTHY';
    final clinical = result?['medical_notes']?.toString() ??
        result?['clinical_observations']?.toString() ??
        '';
    final territory = result?['notes']?.toString() ??
        result?['territory_notes']?.toString() ??
        '';

    _nameController = TextEditingController(text: name);
    _clinicalNotesController = TextEditingController(text: clinical);
    _territoryNotesController = TextEditingController(text: territory);
    _selectedSex = sex;
    _selectedStatus = status;
    _selectedHealth = health;
    _currentVaccinationStatus = _fetchVaccinationStatus();
  }

  void _openTigerRegistration(BuildContext context) {
    final result = widget.inferenceResult;
    final rawEmbedding = result?['embedding'];
    final List<double>? embedding = rawEmbedding is List
        ? rawEmbedding.map((e) => (e as num).toDouble()).toList()
        : null;
    final flank = result?['flank_classifier']?.toString() ??
        result?['flank']?.toString() ??
        'LEFT';

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (pageContext) => Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/images/app_bg.png',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    Container(color: const Color(0xFF162A20)),
              ),
              Container(color: Colors.black.withValues(alpha: 0.6)),
              SafeArea(
                child: TigerRegistrationDialog(
                  embedding: embedding,
                  initialFlank: flank,
                  sourceImagePath: widget.photo?.path,
                  onTigerRegistered: (newRecord) {
                    setState(() {
                      if (widget.inferenceResult != null) {
                        widget.inferenceResult!.addAll(newRecord);
                      }
                      _initFormFields();
                    });
                    widget.onEncounterResultUpdated?.call(newRecord);
                    TigerRegistryPage.reloadRecords();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _clinicalNotesController.dispose();
    _territoryNotesController.dispose();
    super.dispose();
  }

  bool _fetchVaccinationStatus() {
    final result = widget.inferenceResult;
    if (result == null) return false;
    final vax =
        result['is_vaccinated'] ??
        result['vaccinated'] ??
        result['vaccination_status'];
    if (vax is bool) return vax;
    if (vax is num) return vax == 1;
    if (vax is String) {
      return vax.toLowerCase() == 'done' ||
          vax.toLowerCase() == 'vaccinated' ||
          vax.toLowerCase() == 'true' ||
          vax == '1';
    }
    return false;
  }

  String _tr(String en, String mr) => DashboardScreen.tr(en, mr);

  Future<Uint8List?> _readPhoto() async {
    final photo = widget.photo;
    if (photo == null) return null;

    try {
      return await photo.readAsBytes();
    } catch (_) {
      return null;
    }
  }

  Widget _buildDualComparisonView({
    required Uint8List? capturedBytes,
    required String? catalogImagePath,
    required String tigerId,
    required String tigerName,
    required String detectedFlank,
    required String profileFlank,
    required double? similarity,
    required bool isMatchConfirmed,
    required Map<String, dynamic>? detectionBox,
    required double sourceWidth,
    required double sourceHeight,
    required double confidenceScore,
  }) {
    final String? resolvedCatalogPath = DatabaseService.resolveTigerPhotoAsset(
      tigerId: tigerId,
      commonName: tigerName,
      dbPath: catalogImagePath,
      flankSide: profileFlank,
    ) ?? catalogImagePath;

    final bool hasSimilarity = similarity != null;
    final String similarityText = hasSimilarity
        ? '${(similarity * 100).toStringAsFixed(1)}%'
        : '—';
    final Color badgeColor = isMatchConfirmed
        ? Colors.greenAccent
        : const Color(0xFFFFB74D);

    return Container(
      margin: const EdgeInsets.only(top: 14, bottom: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isMatchConfirmed
              ? Colors.greenAccent.withValues(alpha: 0.5)
              : gold.withValues(alpha: 0.4),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: (isMatchConfirmed ? Colors.greenAccent : gold)
                .withValues(alpha: 0.1),
            blurRadius: 16,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Header Row ──
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: gold.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.compare_arrows_rounded,
                  color: gold,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _tr(
                    'Visual Biometric Match',
                    'दृश्य बायोमेट्रिक जुळणी',
                  ),
                  style: const TextStyle(
                    color: goldLight,
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              if (hasSimilarity)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: badgeColor.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isMatchConfirmed
                            ? Icons.verified_rounded
                            : Icons.help_outline_rounded,
                        color: badgeColor,
                        size: 13,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$similarityText ${_tr('Match', 'जुळणी')}',
                        style: TextStyle(
                          color: badgeColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),

          // ── Dual Frame: Captured Photo vs Database Reference ──
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Left: Captured Photo ──
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      margin: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                        color: deepGreen,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: gold.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.camera_alt_outlined,
                            color: gold,
                            size: 11,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              _tr('CAPTURED FIELD', 'फील्ड कॅप्चर'),
                              style: const TextStyle(
                                color: goldLight,
                                fontWeight: FontWeight.w900,
                                fontSize: 9,
                                letterSpacing: 0.5,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        height: 160,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: gold.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (capturedBytes != null)
                              Image.memory(
                                capturedBytes,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => _fallbackThumb(),
                              )
                            else
                              _fallbackThumb(),
                            if (detectionBox != null)
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: _TigerBoundingBoxPainter(
                                    box: detectionBox,
                                    sourceWidth: sourceWidth,
                                    sourceHeight: sourceHeight,
                                    confidence: confidenceScore,
                                    flank: detectedFlank,
                                    isMatchConfirmed: isMatchConfirmed,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${_tr('Flank', 'बाजू')}: $detectedFlank',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: mutedGrey,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ── Center VS Divider ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Column(
                  children: [
                    const SizedBox(height: 80),
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: gold.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: gold.withValues(alpha: 0.6),
                        ),
                      ),
                      child: const Center(
                        child: Text(
                          'VS',
                          style: TextStyle(
                            color: gold,
                            fontWeight: FontWeight.w900,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ── Right: Database Reference Photo ──
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      margin: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                        color: gold.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: gold.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.storage_rounded,
                            color: gold,
                            size: 11,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              _tr('CATALOG REFERENCE', 'कॅटलॉग संदर्भ'),
                              style: const TextStyle(
                                color: goldLight,
                                fontWeight: FontWeight.w900,
                                fontSize: 9,
                                letterSpacing: 0.5,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        height: 160,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isMatchConfirmed
                                ? Colors.greenAccent.withValues(alpha: 0.6)
                                : gold.withValues(alpha: 0.5),
                          ),
                        ),
                        child: TigerReferenceImage(
                          imagePath: resolvedCatalogPath,
                          fit: BoxFit.cover,
                          tigerId: tigerId,
                          commonName: tigerName,
                          flankSide: profileFlank,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$tigerId · $profileFlank',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: gold,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // ── Bottom Summary Banner ──
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: (isMatchConfirmed ? Colors.greenAccent : const Color(0xFFFFB74D))
                  .withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: (isMatchConfirmed ? Colors.greenAccent : const Color(0xFFFFB74D))
                    .withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  isMatchConfirmed
                      ? Icons.check_circle_rounded
                      : Icons.info_outline_rounded,
                  color: isMatchConfirmed
                      ? Colors.greenAccent
                      : const Color(0xFFFFB74D),
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isMatchConfirmed
                        ? _tr(
                            'Visual stripe patterns verified against master catalog profile.',
                            'मास्टर कॅटलॉग प्रोफाइलसह दृश्य पट्टे संरेखन पडताळले.',
                          )
                        : _tr(
                            'Closest catalog match shown. Ranger inspection recommended before confirmation.',
                            'सर्वात जवळची कॅटलॉग जुळणी दर्शविली आहे. पुष्टीपूर्वी तपासणी करा.',
                          ),
                    style: TextStyle(
                      color: isMatchConfirmed
                          ? Colors.greenAccent
                          : const Color(0xFFFFB74D),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _fallbackThumb() {
    return Container(
      color: Colors.black.withValues(alpha: 0.5),
      child: const Center(
        child: Icon(Icons.pets_rounded, size: 28, color: gold),
      ),
    );
  }

  Widget _buildEncounterSelections() {
    final selectedStation =
        widget.cameraStations.any(
          (station) => station['station_id'] == widget.stationId,
        )
        ? widget.stationId
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _tr('Catalog comparison settings', 'कॅटलॉग तुलना सेटिंग्ज'),
          style: const TextStyle(
            color: goldLight,
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: selectedStation,
          isExpanded: true,
          dropdownColor: deepGreen,
          style: const TextStyle(color: white, fontSize: 13),
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.black.withValues(alpha: 0.4),
            labelText: _tr('Required camera station', 'आवश्यक कॅमेरा स्टेशन'),
            labelStyle: const TextStyle(color: mutedGrey),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: gold.withValues(alpha: 0.3)),
            ),
            focusedBorder: const OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(12)),
              borderSide: BorderSide(color: gold),
            ),
          ),
          hint: Text(
            widget.cameraStations.isEmpty
                ? _tr('No stations available', 'स्टेशन उपलब्ध नाही')
                : _tr(
                    'Select station before saving',
                    'जतन करण्यापूर्वी स्टेशन निवडा',
                  ),
            style: const TextStyle(color: mutedGrey),
          ),
          items: widget.cameraStations
              .map(
                (station) => DropdownMenuItem<String>(
                  value: station['station_id'] as String,
                  child: Text(
                    '${station['station_id']} · ${station['sub_range'] ?? station['range_zone'] ?? ''}',
                    style: const TextStyle(color: white),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: widget.isProcessing ? null : widget.onStationChanged,
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: widget.modality,
          isExpanded: true,
          dropdownColor: deepGreen,
          style: const TextStyle(color: white, fontSize: 13),
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.black.withValues(alpha: 0.4),
            labelText: _tr(
              'Reference catalog modality',
              'संदर्भ कॅटलॉग प्रकार',
            ),
            labelStyle: const TextStyle(color: mutedGrey),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: gold.withValues(alpha: 0.3)),
            ),
            focusedBorder: const OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(12)),
              borderSide: BorderSide(color: gold),
            ),
          ),
          items: const [
            DropdownMenuItem(value: 'RGB_DAY', child: Text('RGB_DAY', style: TextStyle(color: white))),
            DropdownMenuItem(value: 'IR_NIGHT', child: Text('IR_NIGHT', style: TextStyle(color: white))),
          ],
          onChanged: widget.isProcessing
              ? null
              : (value) {
                  if (value != null) widget.onModalityChanged(value);
                },
        ),
      ],
    );
  }

  Widget _buildTigerRecordEditCard(String tigerId) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: deepGreen.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: gold.withValues(alpha: 0.6), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 15,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  _tr('Edit Tiger Record: $tigerId', 'वाघाचा रेकॉर्ड संपादित करा: $tigerId'),
                  style: const TextStyle(
                    color: goldLight,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: mutedGrey, size: 22),
                onPressed: () => setState(() => _isEditingRecord = false),
              ),
            ],
          ),
          const Text(
            'Apply instant updates to database fields for this tiger individual.',
            style: TextStyle(color: mutedGrey, fontSize: 11),
          ),
          const Divider(color: gold, thickness: 0.5, height: 24),
          
          // Official Common Name
          const Text(
            'Official Common Name',
            style: TextStyle(color: white, fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _nameController,
            style: const TextStyle(color: white, fontSize: 13),
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.black.withValues(alpha: 0.4),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: gold.withValues(alpha: 0.3)),
              ),
              focusedBorder: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
                borderSide: BorderSide(color: gold),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Biological Sex
          const Text(
            'Biological Sex',
            style: TextStyle(color: white, fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: const Text('♂ Male'),
                  selected: _selectedSex == 'MALE',
                  selectedColor: gold,
                  backgroundColor: Colors.black.withValues(alpha: 0.4),
                  labelStyle: TextStyle(
                    color: _selectedSex == 'MALE' ? deepGreen : white,
                    fontWeight: FontWeight.w800,
                  ),
                  onSelected: (selected) {
                    if (selected) setState(() => _selectedSex = 'MALE');
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ChoiceChip(
                  label: const Text('♀ Female'),
                  selected: _selectedSex == 'FEMALE',
                  selectedColor: gold,
                  backgroundColor: Colors.black.withValues(alpha: 0.4),
                  labelStyle: TextStyle(
                    color: _selectedSex == 'FEMALE' ? deepGreen : white,
                    fontWeight: FontWeight.w800,
                  ),
                  onSelected: (selected) {
                    if (selected) setState(() => _selectedSex = 'FEMALE');
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Reserve Territory Status
          const Text(
            'Reserve Territory Status',
            style: TextStyle(color: white, fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            initialValue: _selectedStatus == 'ACTIVE (Resident Territory)'
                ? 'ACTIVE'
                : _selectedStatus,
            isExpanded: true,
            dropdownColor: deepGreen,
            style: const TextStyle(color: white, fontSize: 13),
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.black.withValues(alpha: 0.4),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: gold.withValues(alpha: 0.3)),
              ),
              focusedBorder: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
                borderSide: BorderSide(color: gold),
              ),
            ),
            items: const [
              DropdownMenuItem(
                value: 'ACTIVE',
                child: Text(
                  'ACTIVE (Resident Territory)',
                  style: TextStyle(color: white),
                ),
              ),
              DropdownMenuItem(
                value: 'DISPLACED',
                child: Text('DISPLACED', style: TextStyle(color: white)),
              ),
              DropdownMenuItem(
                value: 'MISSING',
                child: Text('MISSING', style: TextStyle(color: white)),
              ),
              DropdownMenuItem(
                value: 'DECEASED',
                child: Text('DECEASED', style: TextStyle(color: white)),
              ),
            ],
            onChanged: (val) {
              if (val != null) setState(() => _selectedStatus = val);
            },
          ),
          const SizedBox(height: 16),

          // Veterinary Health Condition
          const Text(
            'Veterinary Health Condition',
            style: TextStyle(color: white, fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: ['HEALTHY', 'INJURED', 'SICK'].map((condition) {
              final isSelected = _selectedHealth == condition;
              return ChoiceChip(
                label: Text(condition),
                selected: isSelected,
                selectedColor: condition == 'HEALTHY' ? Colors.green.shade800 : alertOrange,
                backgroundColor: Colors.black.withValues(alpha: 0.4),
                labelStyle: const TextStyle(
                  color: white,
                  fontWeight: FontWeight.w800,
                ),
                onSelected: (selected) {
                  if (selected) setState(() => _selectedHealth = condition);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          // Vaccination Protocol Status Switch
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: gold.withValues(alpha: 0.2)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _tr('Vaccination Protocol Status', 'लसीकरण प्रोटोकॉल स्थिती'),
                        style: const TextStyle(
                          color: white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _tr(
                          'Mark if this individual has received Canine Distemper Virus (CDV) or Rabies inoculation.',
                          'या प्राण्याला कॅनाइन डिस्टेंपर व्हायरस (CDV) किंवा रेबीजची लस मिळाली असल्यास चिन्हांकित करा.',
                        ),
                        style: const TextStyle(color: mutedGrey, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _currentVaccinationStatus,
                  activeThumbColor: gold,
                  onChanged: (val) {
                    setState(() {
                      _currentVaccinationStatus = val;
                    });
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Clinical & Medical Observations
          const Text(
            'Clinical & Medical Observations',
            style: TextStyle(color: white, fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _clinicalNotesController,
            maxLines: 2,
            style: const TextStyle(color: white, fontSize: 13),
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.black.withValues(alpha: 0.4),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: gold.withValues(alpha: 0.3)),
              ),
              focusedBorder: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
                borderSide: BorderSide(color: gold),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Territory & Identification Notes
          const Text(
            'Territory & Identification Notes',
            style: TextStyle(color: white, fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _territoryNotesController,
            maxLines: 2,
            style: const TextStyle(color: white, fontSize: 13),
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.black.withValues(alpha: 0.4),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: gold.withValues(alpha: 0.3)),
              ),
              focusedBorder: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
                borderSide: BorderSide(color: gold),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Save Button
          ElevatedButton.icon(
            onPressed: () async {
              try {
                final targetId = tigerId.trim();
                final updatedName = _nameController.text.trim();
                final updatedClinical = _clinicalNotesController.text.trim();
                final updatedNotes = _territoryNotesController.text.trim();

                await DatabaseService.updateTigerMasterRecord(
                  tigerId: targetId,
                  commonName: updatedName,
                  sex: _selectedSex,
                  status: _selectedStatus,
                  healthStatus: _selectedHealth,
                  isVaccinated: _currentVaccinationStatus,
                  medicalNotes: updatedClinical,
                  notes: updatedNotes,
                );

                if (widget.inferenceResult != null) {
                  widget.inferenceResult!['tiger_id'] = targetId;
                  widget.inferenceResult!['candidate_tiger_id'] = targetId;
                  widget.inferenceResult!['common_name'] = updatedName;
                  widget.inferenceResult!['candidate_common_name'] = updatedName;
                  widget.inferenceResult!['tiger_sex'] = _selectedSex;
                  widget.inferenceResult!['tiger_status'] = _selectedStatus;
                  widget.inferenceResult!['health_status'] = _selectedHealth;
                  widget.inferenceResult!['health_condition'] = _selectedHealth;
                  widget.inferenceResult!['medical_notes'] = updatedClinical;
                  widget.inferenceResult!['clinical_observations'] = updatedClinical;
                  widget.inferenceResult!['notes'] = updatedNotes;
                  widget.inferenceResult!['territory_notes'] = updatedNotes;
                  widget.inferenceResult!['is_vaccinated'] = _currentVaccinationStatus;
                  widget.inferenceResult!['vaccinated'] = _currentVaccinationStatus;
                  widget.inferenceResult!['matched'] = true;
                  widget.inferenceResult!['detected'] = true;
                  widget.inferenceResult!['needs_review'] = false;
                  widget.inferenceResult!['status'] = 'Catalog match accepted';
                  if ((widget.inferenceResult!['identity_similarity'] as num?) == null ||
                      (widget.inferenceResult!['identity_similarity'] as num) < 0.70) {
                    widget.inferenceResult!['identity_similarity'] = 1.0;
                  }
                }

                TigerRegistryPage.reloadRecords();
                widget.onEncounterResultUpdated?.call(
                  Map<String, dynamic>.from(widget.inferenceResult ?? {}),
                );

                if (mounted) {
                  setState(() {
                    _isEditingRecord = false;
                    _nameController.text = updatedName;
                    _clinicalNotesController.text = updatedClinical;
                    _territoryNotesController.text = updatedNotes;
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: deepGreen,
                      content: Text(
                        _tr(
                          'Master record updated in SQLite database.',
                          'मुख्य रेकॉर्ड SQLite डेटाबेसमध्ये अद्यतनित केला.',
                        ),
                      ),
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: Colors.red.shade900,
                      content: Text('Failed to update SQLite: $e'),
                    ),
                  );
                }
              }
            },
            icon: const Icon(Icons.save_rounded, size: 18),
            label: Text(_tr('Save Master Record Changes', 'मुख्य रेकॉर्ड बदल जतन करा')),
            style: ElevatedButton.styleFrom(
              backgroundColor: gold,
              foregroundColor: deepGreen,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.symmetric(vertical: 14),
              textStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: DashboardScreen.isMarathiNotifier,
      builder: (context, isMarathi, _) {
        final hasPhoto = widget.photo != null;
        final result = widget.inferenceResult;
        final detected = result?['detected'] == true;
        final identitySimilarity = (result?['identity_similarity'] as num?)
            ?.toDouble();
        final isMatchConfirmed =
            detected &&
            result?['matched'] == true &&
            result?['tiger_id'] != null &&
            result?['common_name'] != null &&
            identitySimilarity != null &&
            identitySimilarity >= DatabaseService.reidMatchThreshold;
        final confidenceScore =
            ((result?['confidence'] as num?)?.toDouble() ?? 0)
                .clamp(0.0, 1.0)
                .toDouble();
        final flank =
            result?['flank']?.toString() ?? _tr('Unavailable', 'उपलब्ध नाही');
        final embeddingDimensions =
            result?['embedding_dimensions']?.toString() ?? '—';
        final detectionBox = result?['detection_box'];
        final boxText = detectionBox is Map
            ? '${detectionBox['left']?.toStringAsFixed(0)}, '
                  '${detectionBox['top']?.toStringAsFixed(0)} – '
                  '${detectionBox['right']?.toStringAsFixed(0)}, '
                  '${detectionBox['bottom']?.toStringAsFixed(0)}'
            : '—';
        final matchingStations = widget.cameraStations
            .where((station) => station['station_id'] == widget.stationId)
            .toList(growable: false);
        final selectedStation = matchingStations.isEmpty
            ? null
            : matchingStations.first;
        final needsReview =
            detected &&
            result?['matched'] != true &&
            result?['needs_review'] == true;
        final Color matchColor = isMatchConfirmed
            ? Colors.greenAccent
            : needsReview
            ? const Color(0xFFFFB74D)
            : detected
            ? alertOrange
            : mutedGrey;
        final IconData matchIcon = isMatchConfirmed
            ? Icons.check_circle_outline_rounded
            : needsReview
            ? Icons.manage_search_rounded
            : detected
            ? Icons.warning_amber_rounded
            : Icons.image_not_supported_outlined;
        final String matchTitle = widget.isProcessing
            ? _tr('Analyzing image', 'प्रतिमेचे विश्लेषण सुरू आहे')
            : isMatchConfirmed
            ? _tr('Catalog match accepted', 'कॅटलॉग जुळणी स्वीकारली')
            : needsReview
            ? _tr(
                'Manual review recommended',
                'मॅन्युअल पुनरावलोकन आवश्यक',
              )
            : detected
            ? _tr(
                'Tiger detected; identity unverified',
                'वाघ आढळला; ओळख अपडताळलेली',
              )
            : result?['status'] == 'No tiger detected'
            ? _tr('No tiger detected', 'वाघ आढळला नाही')
            : _tr('No verified detection', 'पडताळलेली ओळख नाही');
        final String matchSubtitle = widget.isProcessing
            ? _tr(
                'Running YOLOv8 & Re-ID inference...',
                'YOLOv8 आणि Re-ID विश्लेषण सुरू...',
              )
            : isMatchConfirmed
            ? _tr(
                'Compared against local biometric catalog',
                'स्थानिक बायोमेट्रिक कॅटलॉगशी तुलना केली',
              )
            : needsReview
            ? '${_tr('Top candidate similarity', 'शीर्ष उमेदवाराची समानता')}: '
                  '${identitySimilarity?.toStringAsFixed(3) ?? '—'} '
                  '(${_tr('below acceptance threshold', 'स्वीकृती मर्यादेखाली')}: ${DatabaseService.reidMatchThreshold.toStringAsFixed(2)})'
            : detected
            ? '${_tr('No catalog identity met the acceptance threshold', 'कोणतीही कॅटलॉग ओळख स्वीकृती मर्यादेपर्यंत पोहोचली नाही')}: '
                  '${identitySimilarity?.toStringAsFixed(3) ?? '—'}'
            : (result?['status']?.toString() ??
                  _tr(
                    'Waiting for model inference',
                    'मॉडेल विश्लेषणाची प्रतीक्षा',
                  ));
        final String? rawTigerId = result?['tiger_id']?.toString() ??
            result?['candidate_tiger_id']?.toString();
        final bool hasKnownId = rawTigerId != null &&
            rawTigerId.isNotEmpty &&
            rawTigerId != 'UNVERIFIED' &&
            rawTigerId != 'अपडताळलेले' &&
            rawTigerId != '—';
        final bool isRecordVerified =
            isMatchConfirmed || (hasKnownId && result?['matched'] == true);
        final String tigerId = (isRecordVerified || hasKnownId) && rawTigerId != null
            ? rawTigerId
            : detected
            ? _tr('UNVERIFIED', 'अपडताळलेले')
            : '—';
        final String targetEditTigerId = hasKnownId
            ? rawTigerId
            : (result?['candidate_tiger_id']?.toString() ?? 'T-01');
        final String tigerName = isRecordVerified
            ? (result?['common_name']?.toString() ??
                result?['candidate_common_name']?.toString() ??
                _nameController.text)
            : needsReview
            ? (result?['candidate_common_name']?.toString() ??
                _tr('Unknown Candidate', 'अज्ञात उमेदवार'))
            : detected
            ? _tr('Unidentified Tiger', 'अनोळखी वाघ')
            : _tr('No tiger detected', 'वाघ आढळला नाही');
        final flankProbabilities = result?['flank_probabilities'];
        final flankConfidence =
            flankProbabilities is List && flankProbabilities.isNotEmpty
            ? (flankProbabilities
                          .map((value) => (value as num).toDouble())
                          .reduce(
                            (left, right) => left > right ? left : right,
                          ) *
                      100)
                  .toStringAsFixed(1)
            : null;
        final embeddingNorm = (result?['embedding_l2_norm'] as num?)
            ?.toDouble();
        final String confidenceText =
            '${(confidenceScore * 100).toStringAsFixed(1)}%';

        return Container(
          color: Colors.transparent,
          padding: const EdgeInsets.only(top: 106.0),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
            children: [
              // ── Header ──
              Row(
                children: [
                  IconButton(
                    onPressed: widget.onBack,
                    icon: const Icon(Icons.arrow_back_rounded),
                    color: gold,
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withValues(alpha: 0.3),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _tr('TIGER ENCOUNTER', 'वाघाचा सामना (ENCOUNTER)'),
                      style: const TextStyle(
                        color: goldLight,
                        fontSize: 13,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: gold.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.wifi_off_rounded,
                          color: mutedGrey,
                          size: 12,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _tr('OFFLINE', 'ऑफलाइन'),
                          style: const TextStyle(
                            color: mutedGrey,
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
              const SizedBox(height: 16),

              // ── Camera / Image Panel ──
              Container(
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
                    filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.45),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: 310,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (hasPhoto)
                                  FutureBuilder<Uint8List?>(
                                    future: _readPhoto(),
                                    builder: (context, snapshot) {
                                      if (snapshot.hasData) {
                                        return Image.memory(
                                          snapshot.data!,
                                          fit: BoxFit.cover,
                                          errorBuilder:
                                              (context, error, stackTrace) {
                                                return _photoPlaceholder(
                                                  _tr(
                                                    'Unable to display this image',
                                                    'हा फोटो दाखवता येत नाही',
                                                  ),
                                                );
                                              },
                                        );
                                      }

                                      if (snapshot.hasError) {
                                        return _photoPlaceholder(
                                          _tr(
                                            'Unable to load this image',
                                            'हा फोटो लोड करता आला नाही',
                                          ),
                                        );
                                      }

                                      return Container(
                                        color: Colors.black.withValues(
                                          alpha: 0.6,
                                        ),
                                        child: const Center(
                                          child: CircularProgressIndicator(
                                            color: gold,
                                          ),
                                        ),
                                      );
                                    },
                                  )
                                else
                                  _photoPlaceholder(
                                    _tr(
                                      'Capture or select a tiger image',
                                      'वाघाचा फोटो काढा किंवा निवडा',
                                    ),
                                  ),
                                if (hasPhoto && detected && detectionBox is Map)
                                  Positioned.fill(
                                    child: CustomPaint(
                                      painter: _TigerBoundingBoxPainter(
                                        box: Map<String, dynamic>.from(detectionBox),
                                        sourceWidth: (result?['source_width'] as num?)?.toDouble() ?? 0,
                                        sourceHeight: (result?['source_height'] as num?)?.toDouble() ?? 0,
                                        confidence: confidenceScore,
                                        flank: flank,
                                        isMatchConfirmed: isMatchConfirmed,
                                      ),
                                    ),
                                  ),

                                Positioned(
                                  left: 16,
                                  top: 16,
                                  child: _darkTag(
                                    Icons.filter_center_focus_rounded,
                                    _tr('Reference frame', 'संदर्भ फ्रेम'),
                                  ),
                                ),
                                if (hasPhoto)
                                  Positioned(
                                    left: 16,
                                    top: 66,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 9,
                                      ),
                                      decoration: BoxDecoration(
                                        color: gold,
                                        borderRadius: BorderRadius.circular(10),
                                        boxShadow: [
                                          BoxShadow(
                                            color: gold.withValues(alpha: 0.4),
                                            blurRadius: 10,
                                          ),
                                        ],
                                      ),
                                      child: Text(
                                        _tr(
                                          'LIVE TFLITE INFERENCE',
                                          'थेट TFLite विश्लेषण',
                                        ),
                                        style: const TextStyle(
                                          color: deepGreen,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 10,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                Positioned(
                                  left: 16,
                                  bottom: 16,
                                  child: _darkTag(
                                    Icons.check_circle_outline_rounded,
                                    hasPhoto
                                        ? _tr('Image loaded', 'फोटो लोड झाला')
                                        : _tr(
                                            'Ready to capture',
                                            'फोटो काढण्यासाठी तयार',
                                          ),
                                    iconColor: hasPhoto ? matchColor : gold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 10,
                                      height: 10,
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
                                    const SizedBox(width: 12),
                                    Text(
                                      widget.isProcessing
                                          ? _tr(
                                              'Analyzing encounter',
                                              'सामन्याचे विश्लेषण सुरू',
                                            )
                                          : hasPhoto
                                          ? _tr('Image ready', 'प्रतिमा तयार')
                                          : _tr(
                                              'Ready to capture',
                                              'फोटो काढण्यासाठी तयार',
                                            ),
                                      style: const TextStyle(
                                        color: white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Padding(
                                  padding: const EdgeInsets.only(left: 22),
                                  child: Text(
                                    _tr(
                                      'YOLO detection • flank classification • Re-ID embedding',
                                      'YOLO शोध • बाजू वर्गीकरण • Re-ID एम्बेडिंग',
                                    ),
                                    style: const TextStyle(
                                      color: mutedGrey,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 24),

                                ElevatedButton.icon(
                                  onPressed:
                                      widget.isCapturing || widget.isProcessing
                                      ? null
                                      : widget.onCapture,
                                  icon:
                                      widget.isCapturing || widget.isProcessing
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            color: deepGreen,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.camera_alt_rounded,
                                          size: 22,
                                        ),
                                  label: Text(
                                    widget.isCapturing || widget.isProcessing
                                        ? _tr(
                                            'ANALYZING PHOTO...',
                                            'फोटोचे विश्लेषण सुरू...',
                                          )
                                        : hasPhoto
                                        ? _tr(
                                            'CAPTURE ANOTHER',
                                            'दुसरा फोटो काढा',
                                          )
                                        : _tr(
                                            'CAPTURE & IDENTIFY',
                                            'फोटो काढा आणि ओळखा',
                                          ),
                                    style: const TextStyle(letterSpacing: 1),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: gold,
                                    foregroundColor: deepGreen,
                                    disabledBackgroundColor: gold.withValues(
                                      alpha: 0.6,
                                    ),
                                    minimumSize: const Size.fromHeight(58),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    textStyle: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                    ),
                                    elevation: 8,
                                    shadowColor: gold.withValues(alpha: 0.3),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed:
                                            widget.isCapturing || widget.isProcessing
                                                ? null
                                                : (widget.onImportGallery ??
                                                    widget.onImport),
                                        icon: const Icon(
                                          Icons.photo_library_rounded,
                                          size: 18,
                                        ),
                                        label: Text(
                                          _tr('GALLERY', 'गॅलरी'),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.8,
                                          ),
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: goldLight,
                                          side: BorderSide(
                                            color: gold.withValues(alpha: 0.4),
                                            width: 1.2,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 14,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed:
                                            widget.isCapturing || widget.isProcessing
                                                ? null
                                                : (widget.onImportSdCard ??
                                                    widget.onImport),
                                        icon: const Icon(
                                          Icons.sd_card_rounded,
                                          size: 18,
                                        ),
                                        label: Text(
                                          _tr('SD CARD', 'SD कार्ड'),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.8,
                                          ),
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: goldLight,
                                          side: BorderSide(
                                            color: gold.withValues(alpha: 0.4),
                                            width: 1.2,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 14,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          // Location Banner
                          Container(
                            color: Colors.black.withValues(alpha: 0.4),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 16,
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.location_on_rounded,
                                  color: gold,
                                  size: 28,
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _tr(
                                          'Location unavailable',
                                          'स्थान उपलब्ध नाही',
                                        ),
                                        style: const TextStyle(
                                          color: white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _tr(
                                          'GPS coordinates not attached',
                                          'GPS निर्देशांक जोडलेले नाहीत',
                                        ),
                                        style: const TextStyle(
                                          color: mutedGrey,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Text(
                                  '—',
                                  style: TextStyle(
                                    color: goldLight,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13,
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
              ),

              if (hasPhoto) ...[
                const SizedBox(height: 24),

                // ── Encounter Result Panel ──
                Container(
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
                        color: Colors.black.withValues(alpha: 0.5),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _tr('Encounter result', 'सामन्याचा निकाल'),
                                    style: const TextStyle(
                                      color: white,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: gold.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: gold.withValues(alpha: 0.5),
                                    ),
                                  ),
                                  child: Text(
                                    result == null
                                        ? _tr('PENDING', 'प्रतीक्षेत')
                                        : (result['status']
                                                  ?.toString()
                                                  .startsWith(
                                                    'Inference failed',
                                                  ) ??
                                              false)
                                        ? _tr('ERROR', 'त्रुटी')
                                        : _tr('LIVE', 'थेट'),
                                    style: const TextStyle(
                                      color: gold,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 24),
                            Row(
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: matchColor.withValues(alpha: 0.2),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: matchColor.withValues(alpha: 0.5),
                                      width: 2,
                                    ),
                                  ),
                                  child: Icon(
                                    matchIcon,
                                    color: matchColor,
                                    size: 30,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        matchTitle,
                                        style: TextStyle(
                                          color: matchColor,
                                          fontSize: 20,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        matchSubtitle,
                                        style: const TextStyle(
                                          color: mutedGrey,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 24),
                            if (!detected) ...[
                              Container(
                                margin: const EdgeInsets.symmetric(vertical: 8),
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: mutedGrey.withValues(alpha: 0.3),
                                    width: 1.5,
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    const Icon(
                                      Icons.image_not_supported_outlined,
                                      size: 56,
                                      color: mutedGrey,
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      _tr(
                                        'Negative Sample / No Tiger Detected',
                                        'नकारात्मक नमुना / वाघ आढळला नाही',
                                      ),
                                      style: const TextStyle(
                                        color: white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      _tr(
                                        'The YOLOv8 on-device model evaluated this frame and confirmed no tiger is present. Biometric feature matching and registration workflows are not applicable.',
                                        'YOLOv8 मॉडेलने या प्रतिमेचे मूल्यांकन केले आणि पुष्टी केली की कोणताही वाघ उपस्थित नाही. बायोमेट्रिक जुळणी आणि नोंदणी प्रवाह लागू नाहीत.',
                                      ),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: mutedGrey,
                                        fontSize: 13,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ] else ...[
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
                                      color: (isRecordVerified || hasKnownId)
                                          ? gold.withValues(alpha: 0.2)
                                          : alertOrange.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: (isRecordVerified || hasKnownId)
                                            ? gold.withValues(alpha: 0.5)
                                            : alertOrange,
                                      ),
                                    ),
                                    child: Text(
                                      tigerId,
                                      style: TextStyle(
                                        color: (isRecordVerified || hasKnownId)
                                            ? gold
                                            : alertOrange,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 13,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                  if (isRecordVerified || hasKnownId)
                                    InkWell(
                                      onTap: () {
                                        setState(() {
                                          _isEditingRecord = !_isEditingRecord;
                                        });
                                      },
                                      borderRadius: BorderRadius.circular(8),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: gold.withValues(alpha: 0.2),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border: Border.all(
                                            color: gold.withValues(alpha: 0.5),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.edit_note_rounded,
                                              color: gold,
                                              size: 16,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              _tr(
                                                'Edit Record',
                                                'रेकॉर्ड संपादित करा',
                                              ),
                                              style: const TextStyle(
                                                color: gold,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                (isRecordVerified || hasKnownId)
                                    ? (_nameController.text.isNotEmpty
                                        ? _nameController.text
                                        : tigerName)
                                    : _tr(
                                        'Unregistered Tiger',
                                        'नोंदणी नसलेला वाघ',
                                      ),
                                style: const TextStyle(
                                  color: white,
                                  fontSize: 34,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -1,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                (isRecordVerified || hasKnownId)
                                    ? _tr(
                                        'Official Master Record Verified from SQLite',
                                        'SQLite मधून अधिकृत मास्टर रेकॉर्ड पडताळला',
                                      )
                                    : '${_tr('Top catalog candidate similarity', 'कॅटलॉग उमेदवाराची समानता')}: ${identitySimilarity != null ? identitySimilarity.toStringAsFixed(4) : '—'} (${_tr('Threshold', 'मर्यादा')}: ${DatabaseService.reidMatchThreshold.toStringAsFixed(2)})',
                                style: const TextStyle(
                                  color: mutedGrey,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),

                              // ── Dual Visual Comparison View (Captured Photo & Database Reference) ──
                              FutureBuilder<Uint8List?>(
                                future: _readPhoto(),
                                builder: (context, photoSnap) {
                                  final rawPath = result?['catalog_image_path'] as String?;
                                  final resolvedPath = DatabaseService.resolveTigerPhotoAsset(
                                    tigerId: targetEditTigerId,
                                    commonName: tigerName,
                                    dbPath: rawPath,
                                    flankSide: (result?['profile_flank'] as String?) ?? flank,
                                  ) ?? rawPath;

                                  return _buildDualComparisonView(
                                    capturedBytes: photoSnap.data,
                                    catalogImagePath: resolvedPath,
                                    tigerId: targetEditTigerId,
                                    tigerName: tigerName,
                                    detectedFlank: flank,
                                    profileFlank: (result?['profile_flank'] as String?) ?? flank,
                                    similarity: identitySimilarity,
                                    isMatchConfirmed: isMatchConfirmed,
                                    detectionBox: detectionBox is Map ? Map<String, dynamic>.from(detectionBox) : null,
                                    sourceWidth: (result?['source_width'] as num?)?.toDouble() ?? 0,
                                    sourceHeight: (result?['source_height'] as num?)?.toDouble() ?? 0,
                                    confidenceScore: confidenceScore,
                                  );
                                },
                              ),

                              if (isRecordVerified || hasKnownId) ...[
                                const SizedBox(height: 12),
                                _detailRow(
                                  _tr('Biological Sex', 'जैविक लिंग'),
                                  _selectedSex,
                                ),
                                _detailRow(
                                  _tr('Territory Status', 'परिसर स्थिती'),
                                  _selectedStatus,
                                ),
                                _detailRow(
                                  _tr('Veterinary Condition', 'आरोग्य स्थिती'),
                                  _selectedHealth,
                                ),
                                _detailRow(
                                  _tr('Vaccination Status', 'लसीकरण स्थिती'),
                                  _currentVaccinationStatus
                                      ? _tr('Inoculated (CDV / Rabies)', 'लसीकरण पूर्ण (CDV / रेबीज)')
                                      : _tr('Unvaccinated / Unknown', 'लस घेतलेली नाही / अज्ञात'),
                                ),
                                if (_clinicalNotesController.text.isNotEmpty)
                                  _detailRow(
                                    _tr(
                                      'Clinical Observations',
                                      'वैद्यकीय निरीक्षणे',
                                    ),
                                    _clinicalNotesController.text,
                                    isLongText: true,
                                  ),
                                if (_territoryNotesController.text.isNotEmpty)
                                  _detailRow(
                                    _tr('Territory Notes', 'परिसर नोंदी'),
                                    _territoryNotesController.text,
                                    isLongText: true,
                                  ),
                                if (selectedStation != null)
                                  _detailRow(
                                    _tr('Station', 'स्टेशन'),
                                    '${selectedStation['station_id']} · ${selectedStation['sub_range']}',
                                  ),
                              ],

                              if (_isEditingRecord && (isRecordVerified || hasKnownId))
                                _buildTigerRecordEditCard(targetEditTigerId),

                              // ── State 1: Needs Manual Review (similarity 0.50–0.64) ──
                              if (!(isRecordVerified || hasKnownId) && needsReview) ...[
                                const SizedBox(height: 16),
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFB74D).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: const Color(0xFFFFB74D).withValues(alpha: 0.7),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.manage_search_rounded,
                                            color: Color(0xFFFFB74D),
                                            size: 20,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              _tr(
                                                'Manual Review Required',
                                                'मॅन्युअल पुनरावलोकन आवश्यक',
                                              ),
                                              style: const TextStyle(
                                                color: Color(0xFFF9DFA5),
                                                fontWeight: FontWeight.w900,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        _tr(
                                          'The biometric pipeline found a candidate below the 65% acceptance threshold. '  
                                          'This individual closely resembles a cataloged tiger but confidence is insufficient for automatic confirmation. '
                                          'Review the candidate and confirm manually.',
                                          'बायोमेट्रिक विश्लेषणाने एक उमेदवार शोधला जो 65% स्वीकृती मर्यादेखाली आहे. '
                                          'हा प्राणी एका कॅटलॉग वाघासारखा दिसतो परंतु आत्मविश्वास अपुरा आहे. '
                                          'उमेदवाराचा आढावा घ्या आणि मॅन्युअली पुष्टी करा.',
                                        ),
                                        style: const TextStyle(
                                          color: Color(0xFFA3A39B),
                                          fontSize: 12,
                                          height: 1.4,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.person_search_rounded,
                                            color: Color(0xFFFFB74D),
                                            size: 16,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              '${_tr('Top candidate', 'शीर्ष उमेदवार')}: '
                                              '${result?['candidate_common_name']?.toString() ?? '—'} '
                                              '(${result?['candidate_tiger_id']?.toString() ?? '—'})',
                                              style: const TextStyle(
                                                color: Color(0xFFF9DFA5),
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.analytics_outlined,
                                            color: Color(0xFFFFB74D),
                                            size: 16,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            '${_tr('Cosine similarity', 'कोसाइन समानता')}: '
                                            '${identitySimilarity?.toStringAsFixed(4) ?? '—'} '
                                            '/ ${DatabaseService.reidMatchThreshold.toStringAsFixed(2)} required',
                                            style: const TextStyle(
                                              color: Color(0xFFA3A39B),
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                // Accept candidate match button
                                ElevatedButton.icon(
                                  onPressed: () async {
                                    final candidateId = result?['candidate_tiger_id']?.toString();
                                    final candidateName = result?['candidate_common_name']?.toString();
                                    if (candidateId != null && candidateId.isNotEmpty) {
                                      final tigerData = await DatabaseService.getTigerById(candidateId);
                                      setState(() {
                                        if (widget.inferenceResult != null) {
                                          widget.inferenceResult!['matched'] = true;
                                          widget.inferenceResult!['detected'] = true;
                                          widget.inferenceResult!['needs_review'] = false;
                                          widget.inferenceResult!['tiger_id'] = candidateId;
                                          widget.inferenceResult!['candidate_tiger_id'] = candidateId;
                                          widget.inferenceResult!['common_name'] = candidateName;
                                          widget.inferenceResult!['candidate_common_name'] = candidateName;
                                          widget.inferenceResult!['identity_similarity'] = 1.0;
                                          widget.inferenceResult!['status'] = 'Catalog match accepted';
                                          if (tigerData != null) {
                                            widget.inferenceResult!.addAll(tigerData);
                                          }
                                        }
                                        _initFormFields();
                                      });
                                      widget.onEncounterResultUpdated?.call(
                                        Map<String, dynamic>.from(widget.inferenceResult ?? {}),
                                      );
                                    }
                                  },
                                  icon: const Icon(Icons.check_circle_rounded, size: 20),
                                  label: Text(_tr('ACCEPT CANDIDATE MATCH', 'उमेदवार जुळणी स्वीकारा')),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: gold,
                                    foregroundColor: deepGreen,
                                    minimumSize: const Size.fromHeight(50),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    textStyle: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                // Allow saving an unverified sighting or registering as new
                                ElevatedButton.icon(
                                  onPressed: widget.onSaveSighting,
                                  icon: const Icon(
                                    Icons.inventory_2_outlined,
                                    size: 20,
                                  ),
                                  label: Text(
                                    _tr(
                                      'SAVE UNVERIFIED SIGHTING',
                                      'अपडताळलेले निरीक्षण जतन करा',
                                    ),
                                    style: const TextStyle(letterSpacing: 1),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFFFB74D),
                                    foregroundColor: const Color(0xFF162A20),
                                    minimumSize: const Size.fromHeight(50),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    textStyle: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                OutlinedButton.icon(
                                  onPressed: () => _openTigerRegistration(context),
                                  icon: const Icon(
                                    Icons.how_to_reg_rounded,
                                    size: 18,
                                  ),
                                  label: Text(
                                    _tr(
                                      'REGISTER AS NEW TIGER',
                                      'नवीन वाघ म्हणून नोंदणी करा',
                                    ),
                                    style: const TextStyle(letterSpacing: 1),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFFFFB74D),
                                    backgroundColor: Colors.black.withValues(alpha: 0.3),
                                    minimumSize: const Size.fromHeight(48),
                                    side: const BorderSide(
                                      color: Color(0xFFFFB74D),
                                      width: 1.5,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    textStyle: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],

                              // ── State 2: Fully unregistered (no match, no review band) ──
                              if (!(isRecordVerified || hasKnownId) && !needsReview) ...[
                                const SizedBox(height: 16),
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: alertOrange.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: alertOrange.withValues(alpha: 0.6),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.info_outline_rounded,
                                            color: alertOrange,
                                            size: 20,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              _tr(
                                                'Unregistered Tiger Individual',
                                                'अनोंदणीकृत वाघ',
                                              ),
                                              style: const TextStyle(
                                                color: goldLight,
                                                fontWeight: FontWeight.w900,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        _tr(
                                          'This tiger has not yet been registered in the master catalog. Register this individual to link its 512-D biometric embedding profile in SQLite.',
                                          'हा वाघ अद्याप मुख्य कॅटलॉगमध्ये नोंदणीकृत नाही. SQLite मध्ये त्याचे 512-D प्रोफाइल जोडण्यासाठी या प्राण्याची नोंदणी करा.',
                                        ),
                                        style: const TextStyle(
                                          color: white,
                                          fontSize: 12,
                                          height: 1.3,
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      ElevatedButton.icon(
                                        onPressed: () =>
                                            _openTigerRegistration(context),
                                        icon: const Icon(
                                          Icons.how_to_reg_rounded,
                                          size: 20,
                                        ),
                                        label: Text(
                                          _tr(
                                            'REGISTER NEW TIGER',
                                            'नवीन वाघाची नोंदणी करा',
                                          ),
                                          style: const TextStyle(
                                            letterSpacing: 1,
                                          ),
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: gold,
                                          foregroundColor: deepGreen,
                                          minimumSize:
                                              const Size.fromHeight(50),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                          textStyle: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],

                              // ── Top-3 Biometric Catalog Matches ──
                              _buildTopMatchesCard(result),

                              const SizedBox(height: 24),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _tr(
                                        'Tiger detection confidence',
                                        'वाघ शोधण्याचा आत्मविश्वास',
                                      ),
                                      style: const TextStyle(
                                        color: mutedGrey,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    confidenceText,
                                    style: TextStyle(
                                      color: isMatchConfirmed
                                          ? goldLight
                                          : alertOrange,
                                      fontSize: 28,
                                      fontWeight: FontWeight.w900,
                                      shadows: [
                                        Shadow(
                                          color: (isMatchConfirmed
                                                  ? gold
                                                  : alertOrange)
                                              .withValues(alpha: 0.4),
                                          blurRadius: 10,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: LinearProgressIndicator(
                                  value: confidenceScore,
                                  minHeight: 8,
                                  backgroundColor: Colors.black54,
                                  color: isMatchConfirmed ? gold : alertOrange,
                                ),
                              ),
                              const SizedBox(height: 24),
                              Divider(
                                color: gold.withValues(alpha: 0.2),
                                thickness: 1,
                              ),
                              const SizedBox(height: 8),
                              _detailRow(
                                _tr('Detected flank', 'ओळखलेली बाजू'),
                                flank,
                              ),
                              if (flankConfidence != null)
                                _detailRow(
                                  _tr('Flank confidence', 'बाजूचा आत्मविश्वास'),
                                  '$flankConfidence%',
                                ),

                              if (isRecordVerified || hasKnownId)
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          _tr(
                                            'Vaccination status',
                                            'लसीकरणाची स्थिती',
                                          ),
                                          style: const TextStyle(
                                            color: mutedGrey,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            _currentVaccinationStatus
                                                ? _tr(
                                                    'Vaccinated',
                                                    'लसीकरण झाले आहे',
                                                  )
                                                : _tr(
                                                    'Unvaccinated',
                                                    'लसीकरण झालेले नाही',
                                                  ),
                                            style: const TextStyle(
                                              color: white,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          if (!_currentVaccinationStatus) ...[
                                            const SizedBox(width: 8),
                                            InkWell(
                                              onTap: () {
                                                setState(() {
                                                  _isEditingRecord =
                                                      !_isEditingRecord;
                                                });
                                              },
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.all(6),
                                                decoration: BoxDecoration(
                                                  color: gold.withValues(
                                                    alpha: 0.2,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  border: Border.all(
                                                    color: gold.withValues(
                                                      alpha: 0.5,
                                                    ),
                                                  ),
                                                ),
                                                child: const Icon(
                                                  Icons.edit_rounded,
                                                  color: gold,
                                                  size: 16,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),

                              _detailRow(
                                _tr('Re-ID embedding', 'Re-ID एम्बेडिंग'),
                                '$embeddingDimensions ${_tr('dimensions', 'परिमाणे')}',
                              ),
                              if (embeddingNorm != null)
                                _detailRow(
                                  _tr(
                                    'Embedding L2 norm',
                                    'एम्बेडिंग L2 नॉर्म',
                                  ),
                                  embeddingNorm.toStringAsFixed(3),
                                ),
                              _detailRow(
                                _tr('Detection box (px)', 'शोध बॉक्स (px)'),
                                boxText,
                              ),
                              _detailRow(
                                  _tr(
                                    'Identity cosine similarity',
                                    'ओळख cosine similarity',
                                  ),
                                  '${identitySimilarity?.toStringAsFixed(4) ?? '—'} (${_tr('Threshold', 'मर्यादा')}: ${DatabaseService.reidMatchThreshold.toStringAsFixed(2)})',
                                ),
                              _detailRow(
                                _tr('Image modality', 'प्रतिमेचा प्रकार'),
                                result?['modality']?.toString() ??
                                    widget.modality,
                              ),
                              const SizedBox(height: 18),
                              _buildEncounterSelections(),

                              const SizedBox(height: 24),

                              ElevatedButton.icon(
                                onPressed: widget.onSaveSighting,
                                icon: const Icon(
                                  Icons.inventory_2_outlined,
                                  size: 20,
                                ),
                                label: Text(
                                  (isRecordVerified || hasKnownId)
                                      ? _tr('SAVE SIGHTING', 'निरीक्षण जतन करा')
                                      : _tr(
                                          'SAVE UNVERIFIED SIGHTING',
                                          'अपडताळलेले निरीक्षण जतन करा',
                                        ),
                                  style: const TextStyle(letterSpacing: 1),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: gold,
                                  foregroundColor: deepGreen,
                                  minimumSize: const Size.fromHeight(58),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                  ),
                                  elevation: 8,
                                  shadowColor: gold.withValues(alpha: 0.3),
                                ),
                              ),
                              const SizedBox(height: 16),

                              OutlinedButton.icon(
                                onPressed: widget.onLogIncident,
                                icon: const Icon(
                                  Icons.warning_amber_rounded,
                                  size: 20,
                                ),
                                label: Text(
                                  _tr('LOG INCIDENT', 'घटनेची नोंद करा'),
                                  style: const TextStyle(letterSpacing: 1),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: alertOrange,
                                  backgroundColor: Colors.black.withValues(
                                    alpha: 0.3,
                                  ),
                                  minimumSize: const Size.fromHeight(56),
                                  side: BorderSide(
                                    color: alertOrange.withValues(alpha: 0.5),
                                    width: 1.5,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _photoPlaceholder(String message) {
    return Container(
      color: Colors.black.withValues(alpha: 0.6),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.pets_rounded,
                size: 60,
                color: gold.withValues(alpha: 0.5),
              ),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: mutedGrey,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _darkTag(IconData icon, String label, {Color? iconColor}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: gold.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: iconColor ?? gold),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              color: white,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopMatchesCard(Map<String, dynamic>? result) {
    final rawMatches = result?['top_matches'];
    final List<Map<String, dynamic>> matches = (rawMatches is List)
        ? rawMatches
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : [];

    if (matches.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: deepGreen.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: gold.withValues(alpha: 0.6), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 15,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: gold.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.leaderboard_rounded,
                  color: gold,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _tr(
                        'Top-3 Biometric Catalog Matches',
                        'शीर्ष-३ बायोमेट्रिक कॅटलॉग जुळण्या',
                      ),
                      style: const TextStyle(
                        color: goldLight,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _tr(
                        'Cosine similarity cross-check against 112 SQLite master vectors',
                        '११२ SQLite मास्टर व्हेक्टर्स विरुद्ध कोसाइन समानता पडताळणी',
                      ),
                      style: const TextStyle(color: mutedGrey, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...matches.map((m) {
            final rank = m['rank'] ?? 1;
            final sim = (m['similarity'] as num?)?.toDouble() ?? 0.0;
            final simPct = (sim * 100).toStringAsFixed(2);
            final tid = m['tiger_id']?.toString() ?? '—';
            final name = m['common_name']?.toString() ?? '—';
            final flank = m['profile_flank']?.toString() ?? '';
            final isVerified = sim >= DatabaseService.reidMatchThreshold;

            final statusColor = isVerified
                ? Colors.greenAccent
                : const Color(0xFFFFB74D);

            final statusText = isVerified
                ? _tr('VERIFIED', 'पडताळले')
                : _tr('REVIEW', 'आढावा');

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: rank == 1
                      ? gold.withValues(alpha: 0.5)
                      : mutedGrey.withValues(alpha: 0.2),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: rank == 1
                              ? gold
                              : mutedGrey.withValues(alpha: 0.3),
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '#$rank',
                          style: TextStyle(
                            color: rank == 1 ? deepGreen : white,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      TigerReferenceImage(
                        imagePath: DatabaseService.resolveTigerPhotoAsset(
                          tigerId: tid,
                          commonName: name,
                          dbPath: m['catalog_image_path'] as String?,
                          flankSide: flank,
                        ) ?? (m['catalog_image_path'] as String?),
                        width: 44,
                        height: 44,
                        borderRadius: BorderRadius.circular(8),
                        tigerId: tid,
                        commonName: name,
                        flankSide: flank,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$name ($tid)',
                              style: const TextStyle(
                                color: white,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                            if (flank.isNotEmpty)
                              Text(
                                '${_tr('Profile Flank', 'प्रोफाइल बाजू')}: $flank',
                                style: const TextStyle(
                                  color: mutedGrey,
                                  fontSize: 10,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: statusColor.withValues(alpha: 0.6),
                              ),
                            ),
                            child: Text(
                              statusText,
                              style: TextStyle(
                                color: statusColor,
                                fontWeight: FontWeight.w900,
                                fontSize: 9,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$simPct% (${sim.toStringAsFixed(4)})',
                            style: TextStyle(
                              color: rank == 1 ? goldLight : white,
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: sim.clamp(0.0, 1.0),
                      minHeight: 5,
                      backgroundColor: Colors.white10,
                      valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value, {bool isLongText = false}) {
    final lowerLabel = label.toLowerCase();
    final bool isMultiline = isLongText ||
        value.length > 20 ||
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
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: gold.withValues(alpha: 0.25),
                  width: 1,
                ),
              ),
              child: Text(
                value,
                style: const TextStyle(
                  color: white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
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
}

class _TigerBoundingBoxPainter extends CustomPainter {
  final Map<String, dynamic> box;
  final double sourceWidth;
  final double sourceHeight;
  final double confidence;
  final String flank;
  final bool isMatchConfirmed;

  _TigerBoundingBoxPainter({
    required this.box,
    required this.sourceWidth,
    required this.sourceHeight,
    required this.confidence,
    required this.flank,
    required this.isMatchConfirmed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (sourceWidth <= 0 || sourceHeight <= 0) return;
    final bLeft = (box['left'] as num?)?.toDouble() ?? 0;
    final bTop = (box['top'] as num?)?.toDouble() ?? 0;
    final bRight = (box['right'] as num?)?.toDouble() ?? 0;
    final bBottom = (box['bottom'] as num?)?.toDouble() ?? 0;
    if (bRight <= bLeft || bBottom <= bTop) return;

    final scaleX = size.width / sourceWidth;
    final scaleY = size.height / sourceHeight;
    final scale = math.max(scaleX, scaleY);

    final renderedWidth = sourceWidth * scale;
    final renderedHeight = sourceHeight * scale;
    final offsetX = (size.width - renderedWidth) / 2;
    final offsetY = (size.height - renderedHeight) / 2;

    final left = offsetX + bLeft * scale;
    final top = offsetY + bTop * scale;
    final right = offsetX + bRight * scale;
    final bottom = offsetY + bBottom * scale;

    final rect = Rect.fromLTRB(left, top, right, bottom);
    final boxColor = isMatchConfirmed ? const Color(0xFFE2B653) : const Color(0xFFE6A817);

    // Glowing stroke
    final strokePaint = Paint()
      ..color = boxColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final glowPaint = Paint()
      ..color = boxColor.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.0
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0);

    canvas.drawRect(rect, glowPaint);
    canvas.drawRect(rect, strokePaint);

    // Technical Corner Brackets
    final cornerLength = math.min(24.0, math.min(rect.width, rect.height) * 0.25);
    final cornerPaint = Paint()
      ..color = const Color(0xFFF9DFA5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.square;

    canvas.drawLine(rect.topLeft, rect.topLeft + Offset(cornerLength, 0), cornerPaint);
    canvas.drawLine(rect.topLeft, rect.topLeft + Offset(0, cornerLength), cornerPaint);
    canvas.drawLine(rect.topRight, rect.topRight + Offset(-cornerLength, 0), cornerPaint);
    canvas.drawLine(rect.topRight, rect.topRight + Offset(0, cornerLength), cornerPaint);
    canvas.drawLine(rect.bottomLeft, rect.bottomLeft + Offset(cornerLength, 0), cornerPaint);
    canvas.drawLine(rect.bottomLeft, rect.bottomLeft + Offset(0, -cornerLength), cornerPaint);
    canvas.drawLine(rect.bottomRight, rect.bottomRight + Offset(-cornerLength, 0), cornerPaint);
    canvas.drawLine(rect.bottomRight, rect.bottomRight + Offset(0, -cornerLength), cornerPaint);

    // Label Badge at Top-Left
    final confPct = (confidence * 100).toStringAsFixed(1);
    final labelText = 'TIGER $confPct%';
    final textSpan = TextSpan(
      text: labelText,
      style: const TextStyle(
        color: Color(0xFF162A20),
        fontSize: 10,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.5,
      ),
    );
    final tp = TextPainter(text: textSpan, textDirection: TextDirection.ltr);
    tp.layout();

    final badgeTop = (rect.top - tp.height - 8) < 4 ? rect.top + 4 : rect.top - tp.height - 8;
    final badgeRect = Rect.fromLTWH(
      rect.left,
      badgeTop,
      tp.width + 12,
      tp.height + 6,
    );
    final badgePaint = Paint()..color = const Color(0xFFE2B653);
    canvas.drawRRect(RRect.fromRectAndRadius(badgeRect, const Radius.circular(6)), badgePaint);
    tp.paint(canvas, Offset(badgeRect.left + 6, badgeRect.top + 3));
  }

  @override
  bool shouldRepaint(covariant _TigerBoundingBoxPainter oldDelegate) {
    return oldDelegate.box != box ||
        oldDelegate.confidence != confidence ||
        oldDelegate.flank != flank ||
        oldDelegate.isMatchConfirmed != isMatchConfirmed;
  }
}
