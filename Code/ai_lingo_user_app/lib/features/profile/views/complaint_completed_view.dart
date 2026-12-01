import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../viewmodels/user_complaints_cubit.dart';
import '../services/user_complaints_service.dart';
import '../widgets/profile_components.dart';
import '..//widgets/custom_card.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_font_sizes.dart';

class ComplaintCompletedView extends StatelessWidget {
  const ComplaintCompletedView({super.key});
  @override
  Widget build(BuildContext context) => ProfilePage(
    title: 'Complaints & Support',
    child: ProfileBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () =>
                      Navigator.pushNamed(context, '/profile/complaints'),
                  child: Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: AppColors.indicatorInactive,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'New complaint',
                      style: TextStyle(
                        fontSize: AppFontSizes.font10,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppDimensions.spaceSm),
              Expanded(
                child: Container(
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'My History',
                    style: TextStyle(
                      fontSize: AppFontSizes.font10,
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.successLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              children: [
                SvgAssetIcon(
                  'circle-check',
                  color: AppColors.success,
                  size: 20,
                ),
                SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Complaint submitted',
                        style: TextStyle(
                          fontSize: AppFontSizes.font12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.success,
                        ),
                      ),
                      Text(
                        'Your requests and their latest status appear below.',
                        style: TextStyle(
                          fontSize: AppFontSizes.font9,
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionTitle('My complaints'),
          const SizedBox(height: 10),
          StreamBuilder<List<UserComplaint>>(
            stream: context.read<UserComplaintsCubit>().watchMine(),
            builder: (context, snapshot) {
              if (snapshot.hasError)
                return Text('Could not load complaints: ${snapshot.error}');
              if (!snapshot.hasData)
                return const Center(child: CircularProgressIndicator());
              final items = snapshot.data!;
              if (items.isEmpty)
                return const Text('You have not submitted any complaints yet.');
              return Column(
                children: [
                  for (final item in items) ...[
                    _ComplaintTile(
                      item: item,
                      onTap: () => Navigator.pushNamed(
                        context,
                        '/profile/complaint-details',
                        arguments: item.id,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: AppDimensions.spaceXl),
          PrimaryButton(
            label: 'Submit New Complaint',
            onPressed: () =>
                Navigator.pushNamed(context, '/profile/complaints'),
          ),
        ],
      ),
    ),
  );
}

class _ComplaintTile extends StatelessWidget {
  const _ComplaintTile({required this.item, required this.onTap});
  final UserComplaint item;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: ProfileCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.title,
                    style: const TextStyle(
                      fontSize: AppFontSizes.font11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                CustomStatusBadge(
                  label: status,
                  tone: item.status == 'resolved'
                      ? CustomTone.success
                      : item.status == 'inProgress'
                      ? CustomTone.info
                      : CustomTone.warning,
                ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              'Request #${item.id}  •  ${item.category}',
              style: const TextStyle(
                fontSize: AppFontSizes.font9,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
