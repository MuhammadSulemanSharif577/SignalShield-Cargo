
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/technical_label.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../widgets/auth_branding.dart';
import '../widgets/auth_text_field.dart';

class LoginView extends ConsumerStatefulWidget {
  const LoginView({super.key});

  @override
  ConsumerState<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends ConsumerState<LoginView> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    final success =
    await ref.read(authViewModelProvider.notifier).signIn(
      identifier: _identifierController.text.trim(),
      password: _passwordController.text,
    );

    if (!mounted) return;

    if (!success) {
      final state = ref.read(authViewModelProvider);

      final message = state.hasError
          ? state.error.toString().replaceFirst('Exception: ', '')
          : 'Unable to sign in. Please try again.';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.surfaceAlt,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authViewModelProvider);
    final isLoading = authState.isLoading;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Responsive horizontal padding.
            final horizontalPadding =
            (constraints.maxWidth * 0.06).clamp(16.0, 36.0);

            // Responsive vertical spacing.
            final verticalSpacing =
            constraints.maxHeight < 500 ? 16.0 : 26.0;

            // Keep the login form from becoming too wide.
            const double maxContentWidth = 460;

            return SingleChildScrollView(
              keyboardDismissBehavior:
              ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: 20,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 40,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: maxContentWidth,
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const AuthBranding(),

                          SizedBox(height: verticalSpacing),

                          const Text(
                            'Welcome Back',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),

                          const SizedBox(height: 17),

                          const TechnicalLabel('Email'),

                          const SizedBox(height: 7),

                          AuthTextField(
                            controller: _identifierController,
                            hint: 'Enter your account email',
                            icon: Icons.mail_outline_rounded,
                            validator: Validators.email,
                            keyboardType: TextInputType.emailAddress,
                          ),

                          const SizedBox(height: 15),

                          const TechnicalLabel(
                            'Access Cipher / Password',
                          ),

                          const SizedBox(height: 7),

                          AuthTextField(
                            controller: _passwordController,
                            hint: 'Enter security key phrase',
                            icon: Icons.lock_outline_rounded,
                            isPassword: true,
                            obscureText: _obscurePassword,
                            onToggleVisibility: () {
                              setState(() {
                                _obscurePassword = !_obscurePassword;
                              });
                            },
                            validator: Validators.password,
                          ),

                          const SizedBox(height: 12),

                          const Text(
                            'Use the credentials provided by your '
                                'administrator. Contact them if you need '
                                'access or a password reset.',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.muted,
                            ),
                          ),

                          const SizedBox(height: 18),

                          PrimaryButton(
                            label: 'Sign In',
                            icon: Icons.lock_open_rounded,
                            isLoading: isLoading,
                            onPressed: _signIn,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
