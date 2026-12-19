import 'dart:ui';
import 'package:flutter/material.dart';

import '../widgets/auth_text_field.dart';
import '../widgets/brand_logo.dart';
import '../widgets/primary_button.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  bool _submitted = false;

  // Premium Dark Theme Colors
  static const Color white = Color(0xFFFFFFFF);
  static const Color deepGreen = Color(0xFF162A20); 
  static const Color gold = Color(0xFFE2B653);
  static const Color goldLight = Color(0xFFF9DFA5);
  static const Color mutedGrey = Color(0xFFA3A39B);

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitted = true);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Demo only: connect an email service to send a reset link.',
        ),
        backgroundColor: deepGreen,
      ),
    );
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
          
          // 2. Subtle Dark Glass Tint Overlay
          Container(color: Colors.black.withValues(alpha: 0.5)),

          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Back Button & Logo
                      Align(
                        alignment: Alignment.centerLeft,
                        child: IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.arrow_back_rounded, color: gold),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black.withValues(alpha: 0.4),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(color: gold.withValues(alpha: 0.3)),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Center(
                        child: BrandLogo(size: 75),
                      ),
                      const SizedBox(height: 28),

                      // Glassmorphism Card Container
                      ClipRRect(
                        borderRadius: BorderRadius.circular(30),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.5),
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
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Text(
                                    'Forgot password?',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: goldLight,
                                      fontSize: 24,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'Enter the email address associated with your ranger account.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: mutedGrey,
                                      height: 1.5,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 28),
                                  if (_submitted) ...[
                                    Container(
                                      padding: const EdgeInsets.all(18),
                                      decoration: BoxDecoration(
                                        color: deepGreen.withValues(alpha: 0.4),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: gold.withValues(alpha: 0.4),
                                        ),
                                      ),
                                      child: const Column(
                                        children: [
                                          Icon(
                                            Icons.mark_email_read_outlined,
                                            size: 42,
                                            color: gold,
                                          ),
                                          SizedBox(height: 12),
                                          Text(
                                            'Request recorded',
                                            style: TextStyle(
                                              color: white,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 17,
                                            ),
                                          ),
                                          SizedBox(height: 8),
                                          Text(
                                            'This is a UI demo. A password-reset email will be sent only after an email service is connected.',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: mutedGrey,
                                              fontSize: 12,
                                              height: 1.4,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 24),
                                    PrimaryButton(
                                      label: 'Back to Sign In',
                                      onPressed: () => Navigator.of(context).pop(),
                                    ),
                                  ] else ...[
                                    Form(
                                      key: _formKey,
                                      child: Column(
                                        children: [
                                          AuthTextField(
                                            controller: _emailController,
                                            label: 'Email address',
                                            hint: 'ranger@example.com',
                                            icon: Icons.alternate_email_rounded,
                                            keyboardType: TextInputType.emailAddress,
                                            validator: (value) {
                                              final email = value?.trim() ?? '';

                                              if (email.isEmpty) {
                                                return 'Please enter your email address.';
                                              }

                                              if (!RegExp(
                                                r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                              ).hasMatch(email)) {
                                                return 'Enter a valid email address.';
                                              }

                                              return null;
                                            },
                                          ),
                                          const SizedBox(height: 24),
                                          PrimaryButton(
                                            label: 'Continue',
                                            icon: Icons.arrow_forward_rounded,
                                            onPressed: _submit,
                                          ),
                                        ],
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
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}