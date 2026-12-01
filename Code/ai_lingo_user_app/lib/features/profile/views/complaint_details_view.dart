import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../services/user_complaints_service.dart';
import '../viewmodels/user_complaints_cubit.dart';
import '../widgets/profile_components.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_font_sizes.dart';

class ComplaintDetailsView extends StatelessWidget {
  const ComplaintDetailsView({super.key});
  @override
  Widget build(BuildContext context) {
    final id = ModalRoute.of(context)?.settings.arguments as String?;
    if (id == null || id.isEmpty) {
      return ProfilePage(
        title: 'Complaint details',
        child: const ProfileBody(child: Text('Complaint not found.')),
      );
    }
    return StreamBuilder<UserComplaint?>(
      stream: context.read<UserComplaintsCubit>().watchById(id),
      builder: (context, snapshot) {
        if (snapshot.hasError)
          return ProfilePage(
            title: 'Complaint details',
            child: ProfileBody(
              child: Text('Could not load complaint: ${snapshot.error}'),
            ),
          );
        if (!snapshot.hasData)
          return ProfilePage(
            title: 'Complaint details',
            child: const ProfileBody(
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        final item = snapshot.data;
        if (item == null)
          return ProfilePage(
            title: 'Complaint details',
            child: const ProfileBody(child: Text('Complaint not found.')),
          );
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
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: background,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      status,
                      style: TextStyle(
                        fontSize: AppFontSizes.font9,
                        color: color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppDimensions.spaceSm),
                Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: AppFontSizes.font17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Request #${item.id}  •  ${item.category}',
                  style: const TextStyle(
                    fontSize: AppFontSizes.font10,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 18),
                ProfileCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Your message',
                        style: TextStyle(
                          fontSize: AppFontSizes.font11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppDimensions.spaceSm),
                      Text(
                        item.description,
                        style: const TextStyle(
                          fontSize: AppFontSizes.font11,
                          height: 1.6,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (item.adminReply != null &&
                    item.adminReply!.trim().isNotEmpty)
                  ProfileCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Support team',
                          style: TextStyle(
                            fontSize: AppFontSizes.font11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: AppDimensions.spaceSm),
                        Text(
                          item.adminReply!,
                          style: const TextStyle(
                            fontSize: AppFontSizes.font11,
                            height: 1.6,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  const Text(
                    'The support team has not replied yet.',
                    style: TextStyle(
                      fontSize: AppFontSizes.font10,
                      color: AppColors.textSecondary,
                    ),
                  ),
                const SizedBox(height: 20),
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
