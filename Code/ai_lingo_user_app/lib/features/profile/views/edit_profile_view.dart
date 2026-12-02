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
import 'package:flutter_bloc/flutter_bloc.dart';
import '../viewmodels/learner_profile_cubit.dart';
import '../viewmodels/learner_profile_state.dart';
import '../widgets/profile_components.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_font_sizes.dart';
import '../../../core/theme/app_colors.dart';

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
  Widget build(BuildContext context) =>
      BlocBuilder<LearnerProfileCubit, LearnerProfileState>(
        builder: (context, state) {
          final p = state.profile;
          final cubit = context.read<LearnerProfileCubit>();
          return ProfilePage(
            title: 'Edit Profile',
            child: ProfileBody(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Column(
                      children: [
                        AvatarCircle(initials: p.avatarInitials, size: 66),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SvgAssetIcon(
                                'trophy',
                                size: 12,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '${p.level} level',
                                style: const TextStyle(
                                  fontSize: AppFontSizes.font9,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () {},
                          child: const Text(
                            'Change Photo',
                            style: TextStyle(
                              fontSize: AppFontSizes.font11,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppDimensions.spaceMd),
                  ProfileField(
                    label: 'Full Name',
                    value: p.fullName,
                    onChanged: cubit.updateName,
                  ),
                  const SizedBox(height: AppDimensions.spaceLg),
                  ProfileField(
                    label: 'Email',
                    value: p.email,
                    onChanged: cubit.updateEmail,
                  ),
                  const SizedBox(height: AppDimensions.spaceLg),
                  ProfileField(
                    label: 'University',
                    value: p.university,
                    onChanged: cubit.updateUniversity,
                  ),
                  const SizedBox(height: 30),
                  PrimaryButton(
                    label: 'Save Changes',
                    onPressed: () {
                      cubit.saveProfile();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Profile changes saved')),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 42,
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: AppFontSizes.font12,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
}
