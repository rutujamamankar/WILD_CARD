// import 'dart:ui';
// import 'package:flutter/material.dart';

// class ProfileScreen extends StatelessWidget {
//   final String email;
//   final String fullName;

//   const ProfileScreen({
//     super.key,
//     required this.email,
//     required this.fullName,
//   });

//   // Premium Dark Theme Colors
//   static const Color white = Color(0xFFFFFFFF);
//   static const Color deepGreen = Color(0xFF162A20);
//   static const Color gold = Color(0xFFE2B653);
//   static const Color goldLight = Color(0xFFF9DFA5);
//   static const Color mutedGrey = Color(0xFFA3A39B);

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: Colors.black,
//       extendBodyBehindAppBar: true,
//       appBar: AppBar(
//         backgroundColor: Colors.transparent,
//         surfaceTintColor: Colors.transparent,
//         elevation: 0,
//         leading: Padding(
//           padding: const EdgeInsets.all(8.0),
//           child: IconButton(
//             icon: const Icon(Icons.arrow_back_rounded, color: gold, size: 24),
//             onPressed: () => Navigator.of(context).pop(),
//             style: IconButton.styleFrom(
//               backgroundColor: Colors.black.withValues(alpha: 0.5),
//             ),
//           ),
//         ),
//         title: Container(
//           padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
//           decoration: BoxDecoration(
//             color: Colors.black.withValues(alpha: 0.6),
//             borderRadius: BorderRadius.circular(10),
//             border: Border.all(color: gold.withValues(alpha: 0.3)),
//           ),
//           child: const Text(
//             'RANGER PROFILE',
//             style: TextStyle(
//               color: goldLight,
//               fontSize: 13,
//               fontWeight: FontWeight.w900,
//               letterSpacing: 1,
//             ),
//           ),
//         ),
//         centerTitle: true,
//       ),
//       body: Stack(
//         fit: StackFit.expand,
//         children: [
//           Image.asset(
//             'assets/images/app_bg.png',
//             fit: BoxFit.cover,
//             errorBuilder: (context, error, stackTrace) =>
//                 Container(color: deepGreen),
//           ),
//           Container(color: Colors.black.withValues(alpha: 0.4)),

//           SingleChildScrollView(
//             padding: const EdgeInsets.fromLTRB(20, 110, 20, 40),
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.stretch,
//               children: [
//                 // ── Ranger Header Card ──
//                 Container(
//                   decoration: BoxDecoration(
//                     borderRadius: BorderRadius.circular(30),
//                     border: Border.all(
//                         color: gold.withValues(alpha: 0.8), width: 1.5),
//                     boxShadow: [
//                       BoxShadow(
//                         color: gold.withValues(alpha: 0.15),
//                         blurRadius: 20,
//                         spreadRadius: 2,
//                       ),
//                     ],
//                   ),
//                   child: ClipRRect(
//                     borderRadius: BorderRadius.circular(28),
//                     child: BackdropFilter(
//                       filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
//                       child: Container(
//                         padding: const EdgeInsets.all(24),
//                         color: Colors.black.withValues(alpha: 0.5),
//                         child: Column(
//                           children: [
//                             Container(
//                               padding: const EdgeInsets.all(4),
//                               decoration: BoxDecoration(
//                                 shape: BoxShape.circle,
//                                 border: Border.all(color: gold, width: 2),
//                                 boxShadow: [
//                                   BoxShadow(
//                                     color: gold.withValues(alpha: 0.3),
//                                     blurRadius: 15,
//                                   ),
//                                 ],
//                               ),
//                               child: const CircleAvatar(
//                                 radius: 46,
//                                 backgroundColor: deepGreen,
//                                 child: Icon(
//                                   Icons.person_outline_rounded,
//                                   size: 50,
//                                   color: gold,
//                                 ),
//                               ),
//                             ),
//                             const SizedBox(height: 16),
//                             const Text(
//                               'Senior Ranger',
//                               style: TextStyle(
//                                 color: gold,
//                                 fontSize: 13,
//                                 fontWeight: FontWeight.w800,
//                                 letterSpacing: 1,
//                               ),
//                             ),
//                             const SizedBox(height: 6),
//                             Text(
//                               fullName.isNotEmpty ? fullName : 'Neha Shejole',
//                               style: const TextStyle(
//                                 color: white,
//                                 fontSize: 28,
//                                 fontWeight: FontWeight.w900,
//                                 letterSpacing: -0.5,
//                               ),
//                             ),
//                             const SizedBox(height: 4),
//                             Text(
//                               email.isNotEmpty ? email : 'ranger@wildcard.wildlife',
//                               style: const TextStyle(
//                                 color: mutedGrey,
//                                 fontSize: 13,
//                                 fontWeight: FontWeight.w600,
//                               ),
//                             ),
//                           ],
//                         ),
//                       ),
//                     ),
//                   ),
//                 ),

//                 const SizedBox(height: 24),

//                 // ── Assignment & Details Box ──
//                 Container(
//                   decoration: BoxDecoration(
//                     borderRadius: BorderRadius.circular(24),
//                     border: Border.all(
//                         color: gold.withValues(alpha: 0.5), width: 1.2),
//                   ),
//                   child: ClipRRect(
//                     borderRadius: BorderRadius.circular(22),
//                     child: BackdropFilter(
//                       filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
//                       child: Container(
//                         padding: const EdgeInsets.symmetric(vertical: 8),
//                         color: Colors.black.withValues(alpha: 0.45),
//                         child: Column(
//                           children: [
//                             _detailRow('Ranger ID', 'WC-RNG-049'),
//                             _divider(),
//                             _detailRow('Email Address', email.isNotEmpty ? email : 'Not provided'),
//                             _divider(),
//                             _detailRow('Assigned Range', 'Kolara & Moharli Range'),
//                             _divider(),
//                             _detailRow('Station Zone', 'Tadoba-Andhari Core Zone'),
//                             _divider(),
//                             _detailRow('Device Status', 'Synced (Offline-First)'),
//                             _divider(),
//                             _detailRow('Security Clearance', 'Level 3 - Field Lead'),
//                           ],
//                         ),
//                       ),
//                     ),
//                   ),
//                 ),

//                 const SizedBox(height: 32),

//                 // ── Sign Out Button ──
//                 OutlinedButton.icon(
//                   onPressed: () {
//                     Navigator.of(context).popUntil((route) => route.isFirst);
//                   },
//                   icon: const Icon(Icons.logout_rounded, size: 20),
//                   label: const Text('SIGN OUT',
//                       style:
//                           TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
//                   style: OutlinedButton.styleFrom(
//                     foregroundColor: Colors.redAccent,
//                     backgroundColor: Colors.black.withValues(alpha: 0.3),
//                     minimumSize: const Size.fromHeight(56),
//                     side: BorderSide(
//                         color: Colors.redAccent.withValues(alpha: 0.5),
//                         width: 1.5),
//                     shape: RoundedRectangleBorder(
//                       borderRadius: BorderRadius.circular(16),
//                     ),
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _detailRow(String label, String value) {
//     return Padding(
//       padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
//       child: Row(
//         children: [
//           Text(
//             label,
//             style: const TextStyle(
//               color: mutedGrey,
//               fontSize: 14,
//               fontWeight: FontWeight.w600,
//             ),
//           ),
//           const Spacer(),
//           Flexible(
//             child: Text(
//               value,
//               textAlign: TextAlign.end,
//               style: const TextStyle(
//                 color: white,
//                 fontSize: 14,
//                 fontWeight: FontWeight.w800,
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _divider() => Divider(
//         color: gold.withValues(alpha: 0.2),
//         height: 1,
//         thickness: 1,
//         indent: 20,
//         endIndent: 20,
//       );
// }


import 'dart:ui';
import 'package:flutter/material.dart';

import '../services/session_service.dart';
import 'dashboard_screen.dart';
import 'login_screen.dart';

class ProfileScreen extends StatelessWidget {
  final String email;
  final String fullName;

  const ProfileScreen({
    super.key,
    required this.email,
    required this.fullName,
  });

  // Premium Dark Theme Colors
  static const Color white = Color(0xFFFFFFFF);
  static const Color deepGreen = Color(0xFF162A20);
  static const Color gold = Color(0xFFE2B653);
  static const Color goldLight = Color(0xFFF9DFA5);
  static const Color mutedGrey = Color(0xFFA3A39B);

  String _tr(String en, String mr) => DashboardScreen.tr(en, mr);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: DashboardScreen.isMarathiNotifier,
      builder: (context, isMarathi, _) {
        final String displayName = fullName.isNotEmpty
            ? fullName
            : _tr('Neha Shejole', 'नेहा शेजोळे');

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
                icon: const Icon(Icons.arrow_back_rounded, color: gold, size: 24),
                onPressed: () => Navigator.of(context).pop(),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black.withValues(alpha: 0.5),
                ),
              ),
            ),
            title: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: gold.withValues(alpha: 0.3)),
              ),
              child: Text(
                _tr('RANGER PROFILE', 'रेंजर प्रोफाइल'),
                style: const TextStyle(
                  color: goldLight,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                ),
              ),
            ),
            centerTitle: true,
            actions: [
              // Language Toggle Button right on the Profile Screen AppBar
              Padding(
                padding: const EdgeInsets.only(right: 12.0),
                child: IconButton(
                  tooltip: _tr('Switch to Marathi', 'इंग्रजीमध्ये बदला'),
                  onPressed: () {
                    DashboardScreen.isMarathiNotifier.value =
                        !DashboardScreen.isMarathiNotifier.value;
                  },
                  icon: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color: gold.withValues(alpha: 0.6), width: 1.5),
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
              ),
            ],
          ),
          body: Stack(
            fit: StackFit.expand,
            children: [
              // Background matches the rest of the application
              Image.asset(
                'assets/images/app_bg.png',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    Container(color: deepGreen),
              ),
              Container(color: Colors.black.withValues(alpha: 0.4)),

              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 110, 20, 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── Ranger Header Card ──
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                            color: gold.withValues(alpha: 0.8), width: 1.5),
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
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: gold, width: 2),
                                    boxShadow: [
                                      BoxShadow(
                                        color: gold.withValues(alpha: 0.3),
                                        blurRadius: 15,
                                      ),
                                    ],
                                  ),
                                  child: const CircleAvatar(
                                    radius: 46,
                                    backgroundColor: deepGreen,
                                    child: Icon(
                                      Icons.person_outline_rounded,
                                      size: 50,
                                      color: gold,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  _tr('Senior Ranger', 'वरिष्ठ रेंजर'),
                                  style: const TextStyle(
                                    color: gold,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  displayName,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: white,
                                    fontSize: 28,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  email.isNotEmpty
                                      ? email
                                      : 'ranger.neha@wildcard.wildlife',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: mutedGrey,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ── Assignment & Details Box ──
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                            color: gold.withValues(alpha: 0.5), width: 1.2),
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
                                  _tr('Ranger ID', 'रेंजर आयडी'),
                                  'WC-RNG-049',
                                ),
                                _divider(),
                                _detailRow(
                                  _tr('Email Address', 'ईमेल पत्ता'),
                                  email.isNotEmpty
                                      ? email
                                      : _tr('Not provided', 'दिलेला नाही'),
                                ),
                                _divider(),
                                _detailRow(
                                  _tr('Assigned Range', 'नेमलेली रेंज'),
                                  _tr('Kolara & Moharli Range',
                                      'कोलारा आणि मोहर्ली रेंज'),
                                ),
                                _divider(),
                                _detailRow(
                                  _tr('Station Zone', 'स्टेशन झोन'),
                                  _tr('Tadoba-Andhari Core Zone',
                                      'ताडोबा-अंधारी कोअर झोन'),
                                ),
                                _divider(),
                                _detailRow(
                                  _tr('Device Status', 'डिव्हाइस स्थिती'),
                                  _tr('Synced (Offline-First)',
                                      'सिंक केलेले (ऑफलाइन-प्रथम)'),
                                ),
                                _divider(),
                                _detailRow(
                                  _tr('Security Clearance', 'सुरक्षा परवानगी'),
                                  _tr('Level 3 - Field Lead',
                                      'स्तर ३ - फिल्ड लीड'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 32),

                    // ── Sign Out Button ──
                    OutlinedButton.icon(
                      onPressed: () async {
                        await SessionService.clearSession();
                        if (!context.mounted) return;
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(),
                          ),
                          (route) => false,
                        );
                      },
                      icon: const Icon(Icons.logout_rounded, size: 20),
                      label: Text(
                        _tr('SIGN OUT', 'बाहेर पडा (SIGN OUT)'),
                        style: const TextStyle(
                            fontWeight: FontWeight.w900, letterSpacing: 1),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                        backgroundColor: Colors.black.withValues(alpha: 0.3),
                        minimumSize: const Size.fromHeight(56),
                        side: BorderSide(
                            color: Colors.redAccent.withValues(alpha: 0.5),
                            width: 1.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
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

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(
              color: mutedGrey,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          Flexible(
            child: Text(
              value,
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