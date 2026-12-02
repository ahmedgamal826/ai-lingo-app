import 'package:ai_lingo_admin_app/core/theme/app_colors.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_button.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_dialog.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_text.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_text_field.dart';
import 'package:ai_lingo_admin_app/features/profile/services/admin_profile_service.dart';
import 'package:ai_lingo_admin_app/features/profile/widgets/profile_page_chrome.dart';
import 'package:flutter/material.dart';

class AdminEditProfileView extends StatefulWidget {
  const AdminEditProfileView({super.key, required this.profile});

  final AdminProfile profile;

  @override
  State<AdminEditProfileView> createState() => _AdminEditProfileViewState();
}

class _AdminEditProfileViewState extends State<AdminEditProfileView> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile.name);
  late final _email = TextEditingController(text: widget.profile.email);
  final _role = TextEditingController(text: AdminProfile.role);
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _role.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      await AdminProfileService.instance.saveName(
        widget.profile,
        _name.text.trim(),
      );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        await CustomDialog.showInfo(
          context,
          title: 'Could not save',
          message:
              'Could not update your name. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _onChangePhoto() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Profile photo uploads are not available yet. '
          'Your avatar uses your initials.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final initials = AdminProfile(
      name: _name.text,
      email: widget.profile.email,
      ref: widget.profile.ref,
    ).initials;

    return Scaffold(
      body: ProfileBackdrop(
        child: Column(
          children: [
            const ProfileHeaderBar(title: 'Edit Profile', showBack: true),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ProfileHeroBanner(
                        child: Column(
                          children: [
                            AdminAvatar(initials: initials, size: 78),
                            const SizedBox(height: 12),
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: _onChangePhoto,
                                borderRadius: BorderRadius.circular(10),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  child: CustomText(
                                    text: 'Change Photo',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                    maxLines: 1,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            const AdminRoleBadge(),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      ProfileSurfaceCard(
                        child: Column(
                          children: [
                            CustomTextField(
                              controller: _name,
                              label: 'Full Name',
                              iconAsset: 'assets/icons/user-round.svg',
                              textInputAction: TextInputAction.done,
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty)
                                  ? 'Please enter your name'
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            CustomTextField(
                              controller: _email,
                              label: 'Email',
                              iconAsset: 'assets/icons/mail.svg',
                              readOnly: true,
                              helperText:
                                  'Email is tied to your sign-in account.',
                            ),
                            const SizedBox(height: 16),
                            CustomTextField(
                              controller: _role,
                              label: 'Role',
                              iconAsset: 'assets/icons/shield-check.svg',
                              readOnly: true,
                              helperText:
                                  'Your role is managed by the system owner.',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 28),
                      CustomDarkButton(
                        text: 'Save Changes',
                        onTap: _save,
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
