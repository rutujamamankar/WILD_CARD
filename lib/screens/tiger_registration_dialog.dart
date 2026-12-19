import 'dart:ui';
import 'package:flutter/material.dart';

import '../services/database_service.dart';
import 'dashboard_screen.dart';
import 'tiger_registry_page.dart';

class TigerRegistrationDialog extends StatefulWidget {
  const TigerRegistrationDialog({
    super.key,
    this.initialTigerId,
    this.embedding,
    this.initialFlank,
    this.sourceImagePath,
    this.isBottomSheet = false,
    required this.onTigerRegistered,
  });

  final String? initialTigerId;
  final List<double>? embedding;
  final String? initialFlank;
  final String? sourceImagePath;
  final bool isBottomSheet;
  final ValueChanged<Map<String, dynamic>> onTigerRegistered;

  @override
  State<TigerRegistrationDialog> createState() =>
      _TigerRegistrationDialogState();
}

class _TigerRegistrationDialogState extends State<TigerRegistrationDialog> {
  static const Color white = Color(0xFFFFFFFF);
  static const Color deepGreen = Color(0xFF162A20);
  static const Color gold = Color(0xFFE2B653);
  static const Color goldLight = Color(0xFFF9DFA5);
  static const Color mutedGrey = Color(0xFFA3A39B);
  static const Color alertOrange = Color(0xFFE6A817);

  final _formKey = GlobalKey<FormState>();
  final _idController = TextEditingController();
  final _nameController = TextEditingController();
  final _clinicalNotesController = TextEditingController();
  final _territoryNotesController = TextEditingController();

  String _selectedSex = 'MALE';
  String _selectedStatus = 'ACTIVE';
  String _selectedHealth = 'HEALTHY';
  bool _isVaccinated = false;
  late String _selectedFlank;
  bool _isSaving = false;
  bool _isLoadingNextId = false;

  String _tr(String en, String mr) => DashboardScreen.tr(en, mr);

  @override
  void initState() {
    super.initState();
    final flank = widget.initialFlank?.toUpperCase();
    _selectedFlank = (flank == 'RIGHT') ? 'RIGHT' : 'LEFT';

    if (widget.initialTigerId != null &&
        widget.initialTigerId!.trim().isNotEmpty) {
      _idController.text = widget.initialTigerId!.trim();
    } else {
      _loadAutoIncrementId();
    }
  }

  Future<void> _loadAutoIncrementId() async {
    setState(() => _isLoadingNextId = true);
    try {
      final nextId = await DatabaseService.getNextTigerId();
      if (mounted && _idController.text.trim().isEmpty) {
        setState(() {
          _idController.text = nextId;
          _isLoadingNextId = false;
        });
      } else if (mounted) {
        setState(() => _isLoadingNextId = false);
      }
    } catch (e) {
      debugPrint('[TigerRegistrationDialog] Error loading auto-increment ID: $e');
      if (mounted) {
        setState(() => _isLoadingNextId = false);
      }
    }
  }

  @override
  void dispose() {
    _idController.dispose();
    _nameController.dispose();
    _clinicalNotesController.dispose();
    _territoryNotesController.dispose();
    super.dispose();
  }

  Future<void> _submitRegistration() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      final tigerId = _idController.text.trim();
      final commonName = _nameController.text.trim();
      final medicalNotes = _clinicalNotesController.text.trim();
      final notes = _territoryNotesController.text.trim();

      await DatabaseService.registerNewTiger(
        tigerId: tigerId,
        commonName: commonName,
        sex: _selectedSex,
        status: _selectedStatus,
        healthStatus: _selectedHealth,
        isVaccinated: _isVaccinated,
        medicalNotes: medicalNotes,
        notes: notes,
        embedding: widget.embedding,
        flankSide: _selectedFlank,
        sourceImagePath: widget.sourceImagePath,
      );
      TigerRegistryPage.reloadRecords();

      final newRecord = <String, dynamic>{
        'tiger_id': tigerId,
        'common_name': commonName,
        'candidate_common_name': commonName,
        'tiger_sex': _selectedSex,
        'tiger_status': _selectedStatus,
        'health_status': _selectedHealth,
        'health_condition': _selectedHealth,
        'is_vaccinated': _isVaccinated,
        'vaccinated': _isVaccinated,
        'medical_notes': medicalNotes,
        'clinical_observations': medicalNotes,
        'notes': notes,
        'territory_notes': notes,
        'profile_flank': _selectedFlank,
        'matched': true,
        'detected': true,
        'status': 'Catalog match accepted',
        'identity_similarity': 1.0,
      };

      if (!mounted) return;
      widget.onTigerRegistered(newRecord);
      Navigator.of(context).pop();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: deepGreen,
          content: Text(
            _tr(
              'Tiger $tigerId ($commonName) registered successfully.',
              'वाघ $tigerId ($commonName) यशस्वीरित्या नोंदणीकृत झाला.',
            ),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade900,
          content: Text(
            _tr(
              'Registration failed: $e',
              'नोंदणी अयशस्वी: $e',
            ),
          ),
        ),
      );
    }
  }

  Widget _buildContent(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag handle for bottom sheet
          if (widget.isBottomSheet)
            Center(
              child: Container(
                margin: const EdgeInsets.only(bottom: 16),
                width: 48,
                height: 5,
                decoration: BoxDecoration(
                  color: gold.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),

          // Header Row
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: gold.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                  border: Border.all(color: gold.withValues(alpha: 0.6), width: 1.5),
                ),
                child: const Icon(
                  Icons.how_to_reg_rounded,
                  color: goldLight,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _tr('Register Tiger Master Record', 'नवीन वाघ मास्टर रेकॉर्ड नोंदणी'),
                      style: const TextStyle(
                        color: goldLight,
                        fontWeight: FontWeight.w900,
                        fontSize: 19,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _tr(
                        'Auto-incremented ID • Biometric Profile • wildcard.db',
                        'स्वयं-व्युत्पन्न आयडी • बायोमेट्रिक प्रोफाइल • wildcard.db',
                      ),
                      style: const TextStyle(
                        color: mutedGrey,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, color: mutedGrey, size: 24),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: gold, thickness: 0.5, height: 16),
          const SizedBox(height: 12),

          // Scrolling Body
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Tiger ID Field (Auto-Incremented)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _tr('Tiger ID', 'वाघ आयडी'),
                        style: const TextStyle(
                          color: white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      if (_isLoadingNextId)
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: gold,
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: gold.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: gold.withValues(alpha: 0.45),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.auto_awesome_rounded,
                                size: 11,
                                color: goldLight,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _tr('Auto-Generated • Editable', 'स्वयं-व्युत्पन्न • संपादनयोग्य'),
                                style: const TextStyle(
                                  color: goldLight,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _idController,
                    style: const TextStyle(
                      color: white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                    textCapitalization: TextCapitalization.characters,
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return _tr('Tiger ID is required', 'वाघ आयडी आवश्यक आहे');
                      }
                      return null;
                    },
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.black.withValues(alpha: 0.4),
                      hintText: 'e.g. T-57',
                      hintStyle: const TextStyle(color: mutedGrey),
                      prefixIcon: const Icon(
                        Icons.tag_rounded,
                        color: gold,
                        size: 20,
                      ),
                      suffixIcon: IconButton(
                        tooltip: _tr(
                          'Regenerate next sequential ID',
                          'पुढील अनुक्रमिक आयडी पुन्हा व्युत्पन्न करा',
                        ),
                        icon: const Icon(
                          Icons.refresh_rounded,
                          color: goldLight,
                          size: 20,
                        ),
                        onPressed: () async {
                          final nextId = await DatabaseService.getNextTigerId();
                          if (mounted) {
                            setState(() {
                              _idController.text = nextId;
                            });
                          }
                        },
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: gold.withValues(alpha: 0.3),
                        ),
                      ),
                      focusedBorder: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                        borderSide: BorderSide(color: gold, width: 1.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 2. Official Common Name
                  Text(
                    _tr('Official Common Name / Call Sign', 'अधिकृत नाव / कॉल साइन'),
                    style: const TextStyle(
                      color: white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _nameController,
                    style: const TextStyle(color: white, fontSize: 14),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return _tr('Common name is required', 'नाव आवश्यक आहे');
                      }
                      return null;
                    },
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.black.withValues(alpha: 0.4),
                      hintText: 'e.g. Sundari / Royal Prince',
                      hintStyle: const TextStyle(color: mutedGrey),
                      prefixIcon: const Icon(
                        Icons.badge_rounded,
                        color: gold,
                        size: 20,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: gold.withValues(alpha: 0.3)),
                      ),
                      focusedBorder: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                        borderSide: BorderSide(color: gold, width: 1.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 3. Biological Sex
                  Text(
                    _tr('Biological Sex', 'जैविक लिंग'),
                    style: const TextStyle(
                      color: white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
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
                      const SizedBox(width: 8),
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
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('? Unknown'),
                          selected: _selectedSex == 'UNKNOWN',
                          selectedColor: gold,
                          backgroundColor: Colors.black.withValues(alpha: 0.4),
                          labelStyle: TextStyle(
                            color: _selectedSex == 'UNKNOWN' ? deepGreen : white,
                            fontWeight: FontWeight.w800,
                          ),
                          onSelected: (selected) {
                            if (selected) setState(() => _selectedSex = 'UNKNOWN');
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 4. Reserve Territory Status
                  Text(
                    _tr('Reserve Territory Status', 'राखीव क्षेत्र स्थिती'),
                    style: const TextStyle(
                      color: white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedStatus,
                    isExpanded: true,
                    dropdownColor: deepGreen,
                    style: const TextStyle(color: white, fontSize: 13),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.black.withValues(alpha: 0.4),
                      prefixIcon: const Icon(Icons.terrain_rounded, color: gold, size: 20),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: gold.withValues(alpha: 0.3)),
                      ),
                      focusedBorder: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                        borderSide: BorderSide(color: gold, width: 1.5),
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'ACTIVE',
                        child: Text('ACTIVE (Resident Territory)'),
                      ),
                      DropdownMenuItem(
                        value: 'UNDER OBSERVATION',
                        child: Text('UNDER OBSERVATION'),
                      ),
                      DropdownMenuItem(
                        value: 'DISPLACED',
                        child: Text('DISPLACED'),
                      ),
                      DropdownMenuItem(
                        value: 'MISSING',
                        child: Text('MISSING'),
                      ),
                      DropdownMenuItem(
                        value: 'DECEASED',
                        child: Text('DECEASED'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedStatus = val);
                    },
                  ),
                  const SizedBox(height: 16),

                  // 5. Veterinary Health Condition
                  Text(
                    _tr('Veterinary Health Condition', 'पशुवैद्यकीय आरोग्य स्थिती'),
                    style: const TextStyle(
                      color: white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: ['HEALTHY', 'INJURED', 'SICK'].map((condition) {
                      final isSelected = _selectedHealth == condition;
                      final Color chipColor = condition == 'HEALTHY'
                          ? Colors.green.shade800
                          : (condition == 'INJURED' ? alertOrange : Colors.red.shade900);
                      return ChoiceChip(
                        label: Text(condition),
                        selected: isSelected,
                        selectedColor: chipColor,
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

                  // 6. Vaccination Protocol Status
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: gold.withValues(alpha: 0.25)),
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
                              const SizedBox(height: 3),
                              Text(
                                _tr(
                                  'Mark if individual has received CDV or Rabies inoculation.',
                                  'प्राण्याला CDV किंवा रेबीजची लस मिळाली असल्यास चिन्हांकित करा.',
                                ),
                                style: const TextStyle(color: mutedGrey, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: _isVaccinated,
                          activeThumbColor: gold,
                          onChanged: (val) => setState(() => _isVaccinated = val),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 7. Detected Flank Profile
                  Text(
                    _tr('Biometric Profile Flank', 'नोंदणीकृत बाजू प्रोफाइल'),
                    style: const TextStyle(
                      color: white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('Left Flank'),
                          selected: _selectedFlank == 'LEFT',
                          selectedColor: gold,
                          backgroundColor: Colors.black.withValues(alpha: 0.4),
                          labelStyle: TextStyle(
                            color: _selectedFlank == 'LEFT' ? deepGreen : white,
                            fontWeight: FontWeight.w800,
                          ),
                          onSelected: (selected) {
                            if (selected) setState(() => _selectedFlank = 'LEFT');
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('Right Flank'),
                          selected: _selectedFlank == 'RIGHT',
                          selectedColor: gold,
                          backgroundColor: Colors.black.withValues(alpha: 0.4),
                          labelStyle: TextStyle(
                            color: _selectedFlank == 'RIGHT' ? deepGreen : white,
                            fontWeight: FontWeight.w800,
                          ),
                          onSelected: (selected) {
                            if (selected) setState(() => _selectedFlank = 'RIGHT');
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 8. Clinical & Medical Observations
                  Text(
                    _tr('Clinical & Medical Observations', 'वैद्यकीय निरीक्षणे'),
                    style: const TextStyle(
                      color: white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _clinicalNotesController,
                    maxLines: 3,
                    style: const TextStyle(color: white, fontSize: 13),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.black.withValues(alpha: 0.4),
                      hintText: _tr(
                        'Notes on scars, vaccinations, conditions...',
                        'व्रण, लसीकरण, शारीरिक स्थितीवरील नोंदी...',
                      ),
                      hintStyle: const TextStyle(color: mutedGrey),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: gold.withValues(alpha: 0.3)),
                      ),
                      focusedBorder: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                        borderSide: BorderSide(color: gold, width: 1.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 9. Territory Notes
                  Text(
                    _tr('Territory & Habitat Notes', 'परिसर आणि अधिवास नोंदी'),
                    style: const TextStyle(
                      color: white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _territoryNotesController,
                    maxLines: 3,
                    style: const TextStyle(color: white, fontSize: 13),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.black.withValues(alpha: 0.4),
                      hintText: _tr(
                        'Notes on sighting location, range corridor...',
                        'स्थान, कॉरिडॉर, पाण्याच्या स्त्रोतांच्या नोंदी...',
                      ),
                      hintStyle: const TextStyle(color: mutedGrey),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: gold.withValues(alpha: 0.3)),
                      ),
                      focusedBorder: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                        borderSide: BorderSide(color: gold, width: 1.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),
          // 10. Prominent Save Button
          ElevatedButton.icon(
            onPressed: _isSaving ? null : _submitRegistration,
            icon: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: deepGreen,
                    ),
                  )
                : const Icon(Icons.save_rounded, size: 22),
            label: Text(
              _isSaving
                  ? _tr('SAVING TO SQLITE...', 'SQLITE मध्ये जतन करत आहे...')
                  : _tr('SAVE TIGER RECORD', 'वाघ रेकॉर्ड जतन करा'),
              style: const TextStyle(
                letterSpacing: 0.8,
                fontWeight: FontWeight.w900,
                fontSize: 15,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: gold,
              foregroundColor: deepGreen,
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              elevation: 8,
              shadowColor: gold.withValues(alpha: 0.4),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isBottomSheet) {
      final sheetHeight =
          (MediaQuery.of(context).size.height * 0.88).clamp(480.0, 850.0);
      return SizedBox(
        height: sheetHeight,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              decoration: BoxDecoration(
                color: const Color(0xFF162A20).withValues(alpha: 0.98),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(32)),
                border:
                    Border.all(color: gold.withValues(alpha: 0.7), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.8),
                    blurRadius: 32,
                    spreadRadius: 6,
                  ),
                ],
              ),
              child: _buildContent(context),
            ),
          ),
        ),
      );
    }

    final dialogHeight =
        (MediaQuery.of(context).size.height * 0.85).clamp(480.0, 760.0);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            height: dialogHeight,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF162A20).withValues(alpha: 0.98),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: gold.withValues(alpha: 0.7), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.7),
                  blurRadius: 28,
                  spreadRadius: 4,
                ),
              ],
            ),
            child: _buildContent(context),
          ),
        ),
      ),
    );
  }
}
