import 'dart:ui';
import 'package:flutter/material.dart';

import '../services/session_service.dart';
import '../widgets/auth_text_field.dart';
import '../widgets/brand_logo.dart';
import '../widgets/primary_button.dart';
import 'dashboard_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _rangerIdController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _acceptedTerms = false;

  static const Color deepGreen = Color(0xFF162A20); 
  static const Color gold = Color(0xFFE2B653);
  static const Color goldLight = Color(0xFFF9DFA5);
  static const Color mutedGrey = Color(0xFFA3A39B);

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _rangerIdController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    if (!_acceptedTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please accept the terms to continue.'),
          backgroundColor: deepGreen,
        ),
      );
      return;
    }

    final email = _emailController.text.trim();
    final name = _nameController.text.trim();

    await SessionService.saveSession(
      email: email,
      name: name,
    );

    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => DashboardScreen(
          userEmail: email,
          userName: name,
        ),
      ),
      (route) => false,
    );
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) {
      return 'Email is required.';
    }

    if (!RegExp(
      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
    ).hasMatch(email)) {
      return 'Enter a valid email address.';
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/app_bg.png',
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => Container(color: deepGreen),
          ),
          Container(color: Colors.black.withValues(alpha: 0.5)),

          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 30, 22, 30),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 480,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(
                        child: BrandLogo(
                          size: 80,
                        ),
                      ),
                      const SizedBox(height: 26),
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
                              child: Form(
                                key: _formKey,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    AuthTextField(
                                      controller: _nameController,
                                      label: 'Full name',
                                      hint: 'Enter your full name',
                                      icon: Icons.person_outline_rounded,
                                      textInputAction: TextInputAction.next,
                                      validator: (value) {
                                        if (value == null || value.trim().length < 2) {
                                          return 'Please enter your full name.';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 18),
                                    AuthTextField(
                                      controller: _emailController,
                                      label: 'Email address',
                                      hint: 'ranger@example.com',
                                      icon: Icons.alternate_email_rounded,
                                      keyboardType: TextInputType.emailAddress,
                                      textInputAction: TextInputAction.next,
                                      validator: _validateEmail,
                                    ),
                                    const SizedBox(height: 18),
                                    AuthTextField(
                                      controller: _rangerIdController,
                                      label: 'Ranger ID',
                                      hint: 'Enter your assigned ranger ID',
                                      icon: Icons.badge_outlined,
                                      textInputAction: TextInputAction.next,
                                      validator: (value) {
                                        if (value == null || value.trim().isEmpty) {
                                          return 'Please enter your ranger ID.';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 18),
                                    AuthTextField(
                                      controller: _passwordController,
                                      label: 'Password',
                                      hint: 'At least 6 characters',
                                      icon: Icons.lock_outline_rounded,
                                      obscureText: _obscurePassword,
                                      textInputAction: TextInputAction.next,
                                      onToggleVisibility: () {
                                        setState(() {
                                          _obscurePassword = !_obscurePassword;
                                        });
                                      },
                                      validator: (value) {
                                        if (value == null || value.length < 6) {
                                          return 'Use at least 6 characters.';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 18),
                                    AuthTextField(
                                      controller: _confirmPasswordController,
                                      label: 'Confirm password',
                                      hint: 'Re-enter your password',
                                      icon: Icons.verified_user_outlined,
                                      obscureText: _obscureConfirmPassword,
                                      textInputAction: TextInputAction.done,
                                      onToggleVisibility: () {
                                        setState(() {
                                          _obscureConfirmPassword = !_obscureConfirmPassword;
                                        });
                                      },
                                      validator: (value) {
                                        if (value == null || value.isEmpty) {
                                          return 'Please confirm your password.';
                                        }
                                        if (value != _passwordController.text) {
                                          return 'Passwords do not match.';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 12),
                                    CheckboxListTile(
                                      value: _acceptedTerms,
                                      onChanged: (value) {
                                        setState(() {
                                          _acceptedTerms = value ?? false;
                                        });
                                      },
                                      activeColor: gold,
                                      checkColor: deepGreen,
                                      contentPadding: EdgeInsets.zero,
                                      controlAffinity: ListTileControlAffinity.leading,
                                      visualDensity: VisualDensity.compact,
                                      title: const Text(
                                        'I agree to the terms and privacy policy.',
                                        style: TextStyle(
                                          color: mutedGrey,
                                          fontSize: 12,
                                          height: 1.4,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                    PrimaryButton(
                                      label: 'Create Account',
                                      icon: Icons.arrow_forward_rounded,
                                      onPressed: _register,
                                    ),
                                    const SizedBox(height: 22),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Divider(
                                            color: gold.withValues(alpha: 0.3),
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 10),
                                          child: Text(
                                            'ALREADY A RANGER?',
                                            style: TextStyle(
                                              color: mutedGrey.withValues(alpha: 0.9),
                                              fontSize: 9,
                                              letterSpacing: 1,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          child: Divider(
                                            color: gold.withValues(alpha: 0.3),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                    Center(
                                      child: Wrap(
                                        alignment: WrapAlignment.center,
                                        children: [
                                          const Text(
                                            'Already registered? ',
                                            style: TextStyle(
                                              color: mutedGrey,
                                              fontSize: 12,
                                            ),
                                          ),
                                          GestureDetector(
                                            onTap: () {
                                              Navigator.of(context).pop();
                                            },
                                            child: const Text(
                                              'Sign in',
                                              style: TextStyle(
                                                color: gold,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w900,
                                                decoration: TextDecoration.underline,
                                                decorationColor: gold,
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
                        ),
                      ),
                      const SizedBox(height: 26),
                      const Text(
                        'OFFLINE-FIRST FIELD COMPANION',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: mutedGrey,
                          fontSize: 9,
                          letterSpacing: 1.3,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.shield_outlined,
                            size: 13,
                            color: gold,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'WILDLIFE PROTECTION PLATFORM',
                            style: TextStyle(
                              color: goldLight,
                              fontSize: 8,
                              letterSpacing: 0.7,
                              fontWeight: FontWeight.w600,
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
        ],
      ),
    );
  }
}