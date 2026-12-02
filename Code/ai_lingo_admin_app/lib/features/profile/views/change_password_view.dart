import 'package:ai_lingo_admin_app/core/theme/app_colors.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_button.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_dialog.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_text.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_text_field.dart';
import 'package:ai_lingo_admin_app/features/profile/widgets/profile_page_chrome.dart';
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
    _new.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  bool get _hasLength => _new.text.length >= 8;
  bool get _hasMix =>
      RegExp(r'[A-Z]').hasMatch(_new.text) &&
      RegExp(r'[a-z]').hasMatch(_new.text) &&
      RegExp(r'\d').hasMatch(_new.text) &&
      RegExp(r'[^A-Za-z0-9]').hasMatch(_new.text);
  bool get _strong => _hasLength && _hasMix;

  Future<void> _update() async {
    if (_saving || !(_formKey.currentState?.validate() ?? false)) return;
    if (!_strong) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null) {
      await CustomDialog.showInfo(
        context,
        title: 'Could not update password',
        message: 'No signed-in admin account was found. Please log in again.',
      );
      return;
    }

    setState(() => _saving = true);
    try {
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
      body: ProfileBackdrop(
        child: Column(
          children: [
            const ProfileHeaderBar(title: 'Change Password', showBack: true),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const ProfileHeroBanner(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CustomText(
                              text: 'A stronger password.\nA safer workspace.',
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                              maxLines: 3,
                            ),
                            SizedBox(height: 8),
                            CustomText(
                              text:
                                  'Choose a unique password you haven’t used before.',
                              fontSize: 13,
                              color: AppColors.textSecondary,
                              height: 1.4,
                              maxLines: 2,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      ProfileSurfaceCard(
                        child: Column(
                          children: [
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
                              validator: (v) => _strong
                                  ? null
                                  : 'Password does not meet the rules',
                            ),
                            const SizedBox(height: 16),
                            CustomTextField(
                              controller: _confirm,
                              label: 'Confirm New Password',
                              obscureText: true,
                              textInputAction: TextInputAction.done,
                              onSubmitted: _update,
                              validator: (v) => v == _new.text
                                  ? null
                                  : 'Passwords do not match',
                            ),
                            const SizedBox(height: 16),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: _strong
                                    ? AppColors.successLight
                                    : AppColors.primaryLight,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: _strong
                                      ? AppColors.success
                                            .withValues(alpha: 0.25)
                                      : AppColors.primarySoft,
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SvgPicture.asset(
                                    'assets/icons/shield-check.svg',
                                    width: 18,
                                    height: 18,
                                    colorFilter: ColorFilter.mode(
                                      _strong
                                          ? AppColors.success
                                          : AppColors.primary,
                                      BlendMode.srcIn,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        CustomText(
                                          text: _strong
                                              ? 'Your new password is strong'
                                              : 'Make your password strong',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          maxLines: 1,
                                        ),
                                        const SizedBox(height: 6),
                                        _Rule(
                                          'At least 8 characters',
                                          _hasLength,
                                        ),
                                        const SizedBox(height: 4),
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
                          ],
                        ),
                      ),
                      const SizedBox(height: 28),
                      CustomDarkButton(
                        text: 'Update Password',
                        onTap: _update,
                        isLoading: _saving,
                      ),
                      const SizedBox(height: 12),
                      CustomLightButton(
                        text: 'Cancel',
                        onTap: () => Navigator.maybePop(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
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
          Icons.check_circle_rounded,
          size: 14,
          color: ok ? AppColors.success : AppColors.indicatorInactive,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: CustomText(
            text: text,
            fontSize: 11,
            color: ok ? AppColors.success : AppColors.textSecondary,
            maxLines: 2,
          ),
        ),
      ],
    );
  }
}
