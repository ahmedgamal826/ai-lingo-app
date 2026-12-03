import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../viewmodels/learner_profile_cubit.dart';
import '../viewmodels/learner_profile_state.dart';
import '../viewmodels/user_complaints_cubit.dart';
import '../widgets/profile_components.dart';

class NewComplaintView extends StatelessWidget {
  const NewComplaintView({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LearnerProfileCubit, LearnerProfileState>(
      builder: (context, s) {
        final c = context.read<LearnerProfileCubit>();
        return ProfilePage(
          title: 'Complaints & Support',
          child: ProfileBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ProfileSegmentedTabs(
                  labels: const ['New complaint', 'My History'],
                  selectedIndex: 0,
                  onChanged: (index) {
                    if (index == 1) {
                      Navigator.pushNamed(
                        context,
                        '/profile/complaint-completed',
                      );
                    }
                  },
                ),
                const SizedBox(height: AppDimensions.spaceXl),
                Text(
                  'How can we help you?',
                  style: AppTextStyles.greeting.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 6),
                Text(
                  'Something not quite right? Tell us what happened and we’ll work to fix it.',
                  style: AppTextStyles.bodySecondary.copyWith(height: 1.5),
                ),
                const SizedBox(height: AppDimensions.spaceXl),
                ProfileCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ProfileField(
                        label: 'Subject',
                        value: s.complaintTitle,
                        hint: 'Briefly describe the issue',
                        onChanged: c.setComplaintTitle,
                      ),
                      const SizedBox(height: AppDimensions.spaceLg),
                      Text(
                        'Category',
                        style: AppTextStyles.cardTitle.copyWith(fontSize: 13),
                      ),
                      const SizedBox(height: AppDimensions.spaceSm),
                      ProfileDropdown(
                        value: s.complaintCategory,
                        options: const [
                          'Quiz & Scoring',
                          'Account',
                          'Technical issue',
                          'Learning content',
                          'Other',
                        ],
                        onChanged: c.setComplaintCategory,
                      ),
                      const SizedBox(height: AppDimensions.spaceLg),
                      ProfileField(
                        label: 'Description',
                        value: s.complaintDescription,
                        hint: 'Tell us more about the issue...',
                        onChanged: c.setComplaintDescription,
                        maxLines: 5,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimensions.spaceXl),
                BlocBuilder<UserComplaintsCubit, UserComplaintsState>(
                  builder: (context, complaintState) => PrimaryButton(
                    label: complaintState.isSubmitting
                        ? 'Submitting...'
                        : 'Submit Complaint',
                    assetIcon: 'send',
                    isLoading: complaintState.isSubmitting,
                    onPressed: () async {
                      if (complaintState.isSubmitting) return;
                      if (s.complaintTitle.trim().isEmpty ||
                          s.complaintDescription.trim().isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Please complete the title and description.',
                            ),
                          ),
                        );
                        return;
                      }
                      final id =
                          await context.read<UserComplaintsCubit>().submit(
                                title: s.complaintTitle,
                                category: s.complaintCategory,
                                description: s.complaintDescription,
                              );
                      if (!context.mounted) return;
                      if (id != null) {
                        Navigator.pushNamed(
                          context,
                          '/profile/complaint-completed',
                        );
                      } else {
                        final message = context
                                .read<UserComplaintsCubit>()
                                .state
                                .errorMessage ??
                            'Could not submit complaint.';
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(message)),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
