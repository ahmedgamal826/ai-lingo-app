import 'package:ai_lingo_user_app/core/theme/app_colors.dart';
import 'package:ai_lingo_user_app/features/auth/models/app_user.dart';
import 'package:ai_lingo_user_app/features/auth/widgets/custom_app_bar.dart';
import 'package:ai_lingo_user_app/features/auth/widgets/custom_button.dart';
import 'package:ai_lingo_user_app/features/auth/widgets/custom_dialog.dart';
import 'package:ai_lingo_user_app/features/auth/widgets/custom_text.dart';
import 'package:ai_lingo_user_app/features/auth/widgets/custom_text_field.dart';
import 'package:ai_lingo_user_app/features/profile/services/learning_preferences_storage.dart';
import 'package:ai_lingo_user_app/features/profile/services/profile_storge.dart';
import 'package:ai_lingo_user_app/features/profile/views/profile_view.dart';
import 'package:ai_lingo_user_app/features/profile/widgets/current_level_chip.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class EditProfileView extends StatefulWidget {
  const EditProfileView({super.key});

  @override
  State<EditProfileView> createState() => _EditProfileViewState();
}

class _EditProfileViewState extends State<EditProfileView> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _universityController = TextEditingController();

  AppUser? _user;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController.addListener(() => setState(() {})); // live initials
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _universityController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final user = await ProfileStorage.getUser();
    final university = await LearningPrefsStorage.loadUniversity();
    if (!mounted) return;
    setState(() {
      _user = user;
      _nameController.text = user?.name ?? '';
      _emailController.text = user?.email ?? '';
      _universityController.text = university;
    });
  }

  Future<void> _save() async {
    if (_saving || !(_formKey.currentState?.validate() ?? false)) return;
    final user = _user;
    if (user == null) return;

    setState(() => _saving = true);
    final name = _nameController.text.trim();
    try {
      // Firestore: users/{uid}  (name + university)
      await FirebaseAuth.instance.currentUser?.updateDisplayName(name);
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({'name': name}, SetOptions(merge: true))
          .timeout(const Duration(seconds: 10));
      await LearningPrefsStorage.saveUniversity(
        _universityController.text.trim(),
      );

      // Local cache (instant display next time, works offline).
      await ProfileStorage.saveUser(
        AppUser(
          uid: user.uid,
          name: name,
          email: user.email,
          role: user.role,
          level: user.level,
          levelCode: user.levelCode,
        ),
      );

      if (!mounted) return;
      Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        CustomDialog.showInfo(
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
                    // ---------------- Avatar ----------------
                    Center(
                      child: Column(
                        children: [
                          ProfileAvatar(
                            initials: profileInitials(_nameController.text),
                            size: 56,
                          ),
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
                          const CurrentLevelChip(),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // ---------------- Fields ----------------
                    CustomTextField(
                      controller: _nameController,
                      label: 'Full Name',
                      hint: 'Your full name',
                      iconAsset: 'assets/icons/user-round.svg',
                      textInputAction: TextInputAction.next,
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Please enter your name'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      controller: _emailController,
                      label: 'Email',
                      hint: 'you@example.com',
                      iconAsset: 'assets/icons/mail.svg',
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      controller: _universityController,
                      label: 'University',
                      hint: 'Your university',
                      iconAsset: 'assets/icons/graduation-cap.svg',
                      textInputAction: TextInputAction.done,
                      helperText:
                          'Optional · helps personalize your learning journey.',
                    ),
                    const SizedBox(height: 32),

                    // ---------------- Buttons ----------------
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
