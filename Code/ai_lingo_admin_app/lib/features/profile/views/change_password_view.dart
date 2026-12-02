import 'package:ai_lingo_admin_app/core/theme/app_colors.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_app_bar.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_button.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_dialog.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_text.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_text_field.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class AdminChangePasswordView extends StatefulWidget {
  const AdminChangePasswordView({super.key});

  @override
  State<AdminChangePasswordView> createState() =>
      _AdminChangePasswordViewState();
}

class _AdminChangePasswordViewState extends State<AdminChangePasswordView> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _new.addListener(() => setState(() {})); // live strength check
  }

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  // ---- password rules ----
  bool get _hasLength => _new.text.length >= 8;
  bool get _hasMix =>
      RegExp(r'[A-Z]').hasMatch(_new.text) &&
      RegExp(r'[a-z]').hasMatch(_new.text) &&
      RegExp(r'\d').hasMatch(_new.text) &&
      RegExp(r'[^A-Za-z0-9]').hasMatch(_new.text);
  bool get _strong => _hasLength && _hasMix;

  Future<void> _update() async {
    if (_saving || !(_formKey.currentState?.validate() ?? false)) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null) return;

    setState(() => _saving = true);
    try {
      // Firebase needs a fresh login before a password change.
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(
          email: user.email!,
          password: _current.text,
        ),
      );
      await user.updatePassword(_new.text);
      if (!mounted) return;
      await CustomDialog.showInfo(
        context,
        title: 'Password updated',
        message: 'Your password was changed successfully.',
      );
      if (mounted) Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      await CustomDialog.showInfo(
        context,
        title: 'Could not update password',
        message: _message(e),
      );
    } catch (_) {
      if (!mounted) return;
      await CustomDialog.showInfo(
        context,
        title: 'Could not update password',
        message: 'Something went wrong. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _message(FirebaseAuthException e) {
    switch (e.code) {
      case 'wrong-password':
      case 'invalid-credential':
        return 'Your current password is incorrect.';
      case 'weak-password':
        return 'The new password is too weak.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return 'No internet connection. Please check your network.';
      case 'requires-recent-login':
        return 'Please log out, log in again and retry.';
      default:
        return e.message ?? 'Something went wrong. Please try again.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryLight,
      body: Column(
        children: [
          const AuthAppBar(title: 'Change Password'),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CustomText(
                      text: 'A stronger password. A safer workspace.',
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                    const SizedBox(height: 12),
                    const CustomText(
                      text: 'Choose a unique password you haven’t used before.',
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                    const SizedBox(height: 20),
                    CustomTextField(
                      controller: _current,
                      label: 'Current Password',
                      obscureText: true,
                      textInputAction: TextInputAction.next,
                      validator: (v) => (v == null || v.isEmpty)
                          ? 'Enter your current password'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      controller: _new,
                      label: 'New Password',
                      obscureText: true,
                      textInputAction: TextInputAction.next,
                      validator: (v) =>
                          _strong ? null : 'Password does not meet the rules',
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      controller: _confirm,
                      label: 'Confirm New Password',
                      obscureText: true,
                      textInputAction: TextInputAction.done,
                      onSubmitted: _update,
                      validator: (v) =>
                          v == _new.text ? null : 'Passwords do not match',
                    ),
                    const SizedBox(height: 16),

                    // ---------------- Strength banner ----------------
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _strong
                            ? AppColors.successLight
                            : AppColors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SvgPicture.asset(
                            'assets/icons/shield-check.svg',
                            width: 16,
                            height: 16,
                            colorFilter: ColorFilter.mode(
                              _strong
                                  ? AppColors.success
                                  : AppColors.textSecondary,
                              BlendMode.srcIn,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CustomText(
                                  text: _strong
                                      ? 'Your new password is strong'
                                      : 'Make your password strong',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  maxLines: 1,
                                ),
                                const SizedBox(height: 4),
                                _Rule('At least 8 characters', _hasLength),
                                const SizedBox(height: 2),
                                _Rule(
                                  'Uppercase, lowercase, number, and symbol',
                                  _hasMix,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 48),

                    CustomDarkButton(
                      text: 'Update Password',
                      onTap: _update,
                      isLoading: _saving,
                    ),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () => Navigator.maybePop(context),
                      child: Container(
                        height: 50,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const CustomText(
                          text: 'Cancel',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule(this.text, this.ok);
  final String text;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          Icons.check,
          size: 10,
          color: ok ? AppColors.success : AppColors.indicatorInactive,
        ),
        const SizedBox(width: 4),
        Expanded(
          child: CustomText(
            text: text,
            fontSize: 9,
            color: ok ? AppColors.success : AppColors.textSecondary,
            maxLines: 1,
          ),
        ),
      ],
    );
  }
}
