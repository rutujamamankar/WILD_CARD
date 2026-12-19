import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/session_service.dart';
import 'dashboard_screen.dart';
import 'login_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final AnimationController _backgroundController;
  late final Animation<double> _logoFade;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoRotation;
  late final Animation<double> _lineWidth;
  late final Animation<double> _circleFade;
  late final Animation<double> _circleScale;
  Timer? _navigationTimer;
  bool _hasNavigated = false;

  // Premium Dark Theme Colors
  static const Color deepGreen = Color(0xFF162A20); 
  static const Color gold = Color(0xFFE2B653);
  static const Color goldLight = Color(0xFFF9DFA5);

  @override
  void initState() {
    super.initState();

    // Main entrance animation.
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );

    _logoFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(
        0.0,
        0.55,
        curve: Curves.easeIn,
      ),
    );

    _logoScale = Tween<double>(
      begin: 0.55,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(
          0.0,
          0.75,
          curve: Curves.elasticOut,
        ),
      ),
    );

    _logoRotation = Tween<double>(
      begin: -0.10,
      end: 0.0,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(
          0.0,
          0.70,
          curve: Curves.easeOutBack,
        ),
      ),
    );

    _lineWidth = Tween<double>(
      begin: 0,
      end: 80,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(
          0.35,
          0.65,
          curve: Curves.easeOutCubic,
        ),
      ),
    );

    // Gentle background animation.
    _backgroundController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    _circleFade = CurvedAnimation(
      parent: _backgroundController,
      curve: Curves.easeInOut,
    );

    _circleScale = Tween<double>(
      begin: 0.82,
      end: 1.08,
    ).animate(
      CurvedAnimation(
        parent: _backgroundController,
        curve: Curves.easeInOut,
      ),
    );

    _controller.forward();
    _backgroundController.repeat(reverse: true);

    _checkLostDataOrSession();
  }

  Future<void> _checkLostDataOrSession() async {
    // 1. Check if Android OS killed MainActivity during ImagePicker camera/gallery capture
    XFile? recoveredPhoto;
    try {
      final lostData = await ImagePicker().retrieveLostData();
      if (!lostData.isEmpty) {
        if (lostData.file != null) {
          recoveredPhoto = lostData.file;
        } else if (lostData.files != null && lostData.files!.isNotEmpty) {
          recoveredPhoto = lostData.files!.first;
        }
        debugPrint('[Splash] Recovered lost image: ${recoveredPhoto?.path}');
      }
    } catch (e) {
      debugPrint('[Splash] Error checking lost data: $e');
    }

    final session = await SessionService.getSession();

    if (!mounted) return;

    // If a photo was recovered from a killed camera activity, navigate immediately to Encounter screen
    if (recoveredPhoto != null) {
      _navigateToTarget(
        isLoggedIn: session['isLoggedIn'] == true,
        email: session['email'] as String? ?? 'ranger@wildcard.gov',
        name: session['name'] as String? ?? 'Ranger',
        recoveredPhoto: recoveredPhoto,
        immediate: true,
      );
      return;
    }

    // Normal launch: wait for the splash animation, then route according to session
    _navigationTimer = Timer(
      const Duration(milliseconds: 3200),
      () {
        if (!mounted) return;
        _navigateToTarget(
          isLoggedIn: session['isLoggedIn'] == true,
          email: session['email'] as String? ?? '',
          name: session['name'] as String? ?? '',
          recoveredPhoto: null,
          immediate: false,
        );
      },
    );
  }

  void _navigateToTarget({
    required bool isLoggedIn,
    required String email,
    required String name,
    required XFile? recoveredPhoto,
    required bool immediate,
  }) {
    if (_hasNavigated || !mounted) return;
    _hasNavigated = true;
    _navigationTimer?.cancel();

    final Widget targetScreen = isLoggedIn
        ? DashboardScreen(
            userEmail: email,
            userName: name,
            initialIndex: recoveredPhoto != null ? 1 : 0,
            initialPhoto: recoveredPhoto,
          )
        : const LoginScreen();

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => targetScreen,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: animation,
            child: child,
          );
        },
        transitionDuration: Duration(milliseconds: immediate ? 200 : 500),
      ),
    );
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    _controller.dispose();
    _backgroundController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. HD Blurred Nature Background
          Image.asset(
            'assets/images/app_bg.png',
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => Container(color: deepGreen),
          ),
          
          // 2. Dark Glass Tint Overlay
          Container(color: Colors.black.withValues(alpha: 0.5)),

          // Top-right animated decorative rings.
          Positioned(
            top: -105,
            right: -105,
            child: _decorativeCircle(270),
          ),

          // Bottom-left animated decorative rings.
          Positioned(
            bottom: -130,
            left: -95,
            child: _decorativeCircle(310),
          ),

          // Subtle central ambient glow.
          Center(
            child: AnimatedBuilder(
              animation: _backgroundController,
              builder: (context, child) {
                return Container(
                  width: 270 * _circleScale.value,
                  height: 270 * _circleScale.value,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: gold.withValues(
                      alpha: 0.05 * _circleFade.value,
                    ),
                  ),
                );
              },
            ),
          ),

          // Centered Tiger GIF, Loading Line, and app identity.
          Center(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                return Opacity(
                  opacity: _logoFade.value.clamp(0.0, 1.0),
                  child: Transform.rotate(
                    angle: _logoRotation.value,
                    child: Transform.scale(
                      scale: _logoScale.value,
                      child: child,
                    ),
                  ),
                );
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'WILDCARD',
                    style: TextStyle(
                      color: goldLight,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'RANGER FIELD COMPANION',
                    style: TextStyle(
                      color: Color(0xFFA3A39B),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Tiger Running GIF without outline box
                  SizedBox(
                    height: 110,
                    width: 220,
                    child: Image.asset(
                      'assets/images/tiger_running.gif',
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => const Center(
                        child: Icon(Icons.pets_rounded, color: gold, size: 48),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Loading Line below Tiger GIF
                  AnimatedBuilder(
                    animation: _lineWidth,
                    builder: (context, child) {
                      return Container(
                        width: _lineWidth.value,
                        height: 3,
                        decoration: const BoxDecoration(
                          color: gold,
                          borderRadius: BorderRadius.all(
                            Radius.circular(10),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  // Small Italic Code Phrase
                  const Text(
                    'Every track tells a story..!',
                    style: TextStyle(
                      color: goldLight,
                      fontSize: 8,
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _decorativeCircle(double size) {
    return AnimatedBuilder(
      animation: _backgroundController,
      builder: (context, child) {
        return Opacity(
          opacity: (0.45 + _circleFade.value * 0.35)
              .clamp(0.0, 1.0),
          child: Transform.scale(
            scale: _circleScale.value,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: gold.withValues(
                    alpha: 0.2,
                  ),
                  width: 1.5,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}