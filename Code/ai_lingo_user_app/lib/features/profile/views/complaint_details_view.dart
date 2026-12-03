import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../services/user_complaints_service.dart';
import '../viewmodels/user_complaints_cubit.dart';
import '../widgets/profile_components.dart';

class ComplaintDetailsView extends StatelessWidget {
  const ComplaintDetailsView({super.key});

  @override
  Widget build(BuildContext context) {
    final id = ModalRoute.of(context)?.settings.arguments as String?;
    if (id == null || id.isEmpty) {
      return const ProfilePage(
        title: 'Complaint details',
        child: ProfileBody(child: Text('Complaint not found.')),
      );
    }

    return StreamBuilder<UserComplaint?>(
      stream: context.read<UserComplaintsCubit>().watchById(id),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ProfilePage(
            title: 'Complaint details',
            child: ProfileBody(
              child: Text(
                'Could not load complaint: ${snapshot.error}',
                style: AppTextStyles.bodySecondary,
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const ProfilePage(
            title: 'Complaint details',
            child: ProfileBody(
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        final item = snapshot.data;
        if (item == null) {
          return const ProfilePage(
            title: 'Complaint details',
            child: ProfileBody(child: Text('Complaint not found.')),
          );
        }

        final status = item.status == 'resolved'
            ? 'Solved'
            : item.status == 'inProgress'
                ? 'In Progress'
                : 'Pending';
        final color = item.status == 'resolved'
            ? AppColors.success
            : item.status == 'inProgress'
                ? AppColors.primary
                : AppColors.warning;
        final background = item.status == 'resolved'
            ? AppColors.successLight
            : item.status == 'inProgress'
                ? AppColors.primaryLight
                : AppColors.warningLight;

        return ProfilePage(
          title: 'Request #${item.id}',
          child: ProfileBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: background,
                      borderRadius:
                          BorderRadius.circular(AppDimensions.radiusFull),
                    ),
                    child: Text(
                      status,
                      style: TextStyle(
                        fontSize: 11,
                        color: color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppDimensions.spaceMd),
                Text(
                  item.title,
                  style: AppTextStyles.greeting.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 6),
                Text(
                  'Request #${item.id}  •  ${item.category}',
                  style: AppTextStyles.meta,
                ),
                const SizedBox(height: AppDimensions.spaceLg),
                ProfileCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your message',
                        style: AppTextStyles.cardTitle.copyWith(fontSize: 13),
                      ),
                      const SizedBox(height: AppDimensions.spaceSm),
                      Text(
                        item.description,
                        style: AppTextStyles.bodySecondary.copyWith(
                          height: 1.55,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (item.adminReply != null &&
                    item.adminReply!.trim().isNotEmpty)
                  ProfileCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Support team',
                          style: AppTextStyles.cardTitle.copyWith(fontSize: 13),
                        ),
                        const SizedBox(height: AppDimensions.spaceSm),
                        Text(
                          item.adminReply!,
                          style: AppTextStyles.bodySecondary.copyWith(
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Text(
                    'The support team has not replied yet.',
                    style: AppTextStyles.bodySecondary,
                  ),
                const SizedBox(height: 24),
                PrimaryButton(
                  label: 'Back to My Requests',
                  onPressed: () => Navigator.pushReplacementNamed(
                    context,
                    '/profile/complaint-completed',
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
