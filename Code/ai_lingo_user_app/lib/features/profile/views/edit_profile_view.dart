import 'package:ai_lingo_user_app/core/theme/app_colors.dart';
import 'package:ai_lingo_user_app/core/theme/app_dimensions.dart';
import 'package:ai_lingo_user_app/core/theme/app_text_styles.dart';
import 'package:ai_lingo_user_app/features/auth/models/app_user.dart';
import 'package:ai_lingo_user_app/features/auth/widgets/custom_dialog.dart';
import 'package:ai_lingo_user_app/features/profile/services/learning_preferences_storage.dart';
import 'package:ai_lingo_user_app/features/profile/services/profile_storge.dart';
import 'package:ai_lingo_user_app/features/profile/views/profile_view.dart';
import 'package:ai_lingo_user_app/features/profile/widgets/current_level_chip.dart';
import 'package:ai_lingo_user_app/features/profile/widgets/profile_components.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../viewmodels/learner_profile_cubit.dart';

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
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController.addListener(() => setState(() {}));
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

    final cubit = context.read<LearnerProfileCubit>();
    if (user != null) {
      cubit.updateName(user.name);
      cubit.updateEmail(user.email);
    }
    cubit.updateUniversity(university);

    setState(() {
      _user = user;
      _nameController.text = user?.name ?? '';
      _emailController.text = user?.email ?? '';
      _universityController.text = university;
      _loading = false;
    });
  }

  Future<void> _save() async {
    if (_saving || !(_formKey.currentState?.validate() ?? false)) return;
    final user = _user;
    if (user == null) return;

    setState(() => _saving = true);
    final name = _nameController.text.trim();
    final university = _universityController.text.trim();
    try {
      await FirebaseAuth.instance.currentUser?.updateDisplayName(name);
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({'name': name}, SetOptions(merge: true))
          .timeout(const Duration(seconds: 10));
      await LearningPrefsStorage.saveUniversity(university);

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
      final cubit = context.read<LearnerProfileCubit>();
      cubit.updateName(name);
      cubit.updateUniversity(university);
      cubit.saveProfile();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile changes saved')),
      );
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
    final initials = profileInitials(
      _nameController.text.trim().isEmpty
          ? (_user?.name ?? 'Learner')
          : _nameController.text,
    );

    return ProfilePage(
      title: 'Edit Profile',
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : ProfileBody(
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Column(
                        children: [
                          ProfileAvatar(initials: initials, size: 76),
                          const SizedBox(height: 12),
                          const CurrentLevelChip(),
                          const SizedBox(height: 4),
                          TextButton(
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Photo upload will be available soon.',
                                  ),
                                ),
                              );
                            },
                            child: Text(
                              'Change Photo',
                              style: AppTextStyles.link.copyWith(fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppDimensions.spaceLg),
                    ProfileCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Full Name', style: AppTextStyles.cardTitle),
                          const SizedBox(height: AppDimensions.spaceSm),
                          TextFormField(
                            controller: _nameController,
                            textInputAction: TextInputAction.next,
                            style: AppTextStyles.bodySecondary.copyWith(
                              color: AppColors.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                            decoration: ProfileInputStyle.decoration(
                              hintText: 'Your full name',
                            ),
                            validator: (v) {
                              if (v == null || v.trim().length < 2) {
                                return 'Enter at least 2 characters';
                              }
                              return null;
                            },
                            onChanged: context
                                .read<LearnerProfileCubit>()
                                .updateName,
                          ),
                          const SizedBox(height: AppDimensions.spaceLg),
                          Text('Email', style: AppTextStyles.cardTitle),
                          const SizedBox(height: AppDimensions.spaceSm),
                          TextFormField(
                            controller: _emailController,
                            readOnly: true,
                            style: AppTextStyles.bodySecondary.copyWith(
                              color: AppColors.textSecondary,
                              fontSize: 14,
                            ),
                            decoration: ProfileInputStyle.decoration(
                              hintText: 'Email',
                              suffixIcon: const Padding(
                                padding: EdgeInsets.all(AppDimensions.spaceSm),
                                child: SvgAssetIcon(
                                  'key-round',
                                  size: AppDimensions.iconSm,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppDimensions.spaceLg),
                          Text('University', style: AppTextStyles.cardTitle),
                          const SizedBox(height: AppDimensions.spaceSm),
                          TextFormField(
                            controller: _universityController,
                            textInputAction: TextInputAction.done,
                            style: AppTextStyles.bodySecondary.copyWith(
                              color: AppColors.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                            decoration: ProfileInputStyle.decoration(
                              hintText: 'Your university (optional)',
                            ),
                            onChanged: context
                                .read<LearnerProfileCubit>()
                                .updateUniversity,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                    PrimaryButton(
                      label: 'Save Changes',
                      isLoading: _saving,
                      onPressed: _save,
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: TextButton(
                        onPressed:
                            _saving ? null : () => Navigator.pop(context),
                        child: Text(
                          'Cancel',
                          style: AppTextStyles.bodySecondary.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
