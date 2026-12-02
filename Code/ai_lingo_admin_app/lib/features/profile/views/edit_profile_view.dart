import 'package:ai_lingo_admin_app/core/theme/app_colors.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_app_bar.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_button.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_dialog.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_text.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_text_field.dart';
import 'package:ai_lingo_admin_app/features/profile/services/admin_profile_service.dart';
import 'package:ai_lingo_admin_app/features/profile/views/admin_profile_view.dart';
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
    _name.addListener(() => setState(() {})); // live initials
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
              'Could not reach the server. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final initials = AdminProfile(
      ref: widget.profile.ref,
      name: _name.text,
      email: widget.profile.email,
    ).initials;

    return Scaffold(
      backgroundColor: AppColors.primaryLight,
      body: Column(
        children: [
          const AuthAppBar(title: 'Edit Profile'),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Column(
                        children: [
                          AdminAvatar(initials: initials, size: 56),
                          const SizedBox(height: 9),
                          GestureDetector(
                            onTap: () {}, // TODO: pick a photo
                            child: const CustomText(
                              text: 'Change Photo',
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                              maxLines: 1,
                            ),
                          ),
                          const SizedBox(height: 9),
                          const AdminRoleBadge(),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    CustomTextField(
                      controller: _name,
                      label: 'Full Name',
                      iconAsset: 'assets/icons/user-round.svg',
                      textInputAction: TextInputAction.done,
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Please enter your name'
                          : null,
                    ),
                    const SizedBox(height: 16),

                    // Email and role are managed by the system, not editable.
                    IgnorePointer(
                      child: CustomTextField(
                        controller: _email,
                        label: 'Email',
                        iconAsset: 'assets/icons/mail.svg',
                      ),
                    ),
                    const SizedBox(height: 16),
                    IgnorePointer(
                      child: CustomTextField(
                        controller: _role,
                        label: 'Role',
                        iconAsset: 'assets/icons/shield-check.svg',
                        helperText: 'Your role is managed by the system owner.',
                      ),
                    ),
                    const SizedBox(height: 56),

                    CustomDarkButton(
                      text: 'Save Changes',
                      onTap: _save,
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
