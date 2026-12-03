import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../services/user_complaints_service.dart';
import '../viewmodels/user_complaints_cubit.dart';
import '../widgets/custom_card.dart';
import '../widgets/profile_components.dart';

class ComplaintCompletedView extends StatelessWidget {
  const ComplaintCompletedView({super.key});

  @override
  Widget build(BuildContext context) => ProfilePage(
        title: 'Complaints & Support',
        child: ProfileBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProfileSegmentedTabs(
                labels: const ['New complaint', 'My History'],
                selectedIndex: 1,
                onChanged: (index) {
                  if (index == 0) {
                    Navigator.pushNamed(context, '/profile/complaints');
                  }
                },
              ),
              const SizedBox(height: AppDimensions.spaceLg),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.successLight,
                  borderRadius:
                      BorderRadius.circular(AppDimensions.radiusMd),
                ),
                child: Row(
                  children: [
                    const SvgAssetIcon(
                      'circle-check',
                      color: AppColors.success,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Complaint submitted',
                            style: AppTextStyles.cardTitle.copyWith(
                              fontSize: 13,
                              color: AppColors.success,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Your requests and their latest status appear below.',
                            style: AppTextStyles.meta.copyWith(
                              color: AppColors.success,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppDimensions.spaceXl),
              const SectionTitle('My complaints'),
              const SizedBox(height: AppDimensions.spaceMd),
              StreamBuilder<List<UserComplaint>>(
                stream: context.read<UserComplaintsCubit>().watchMine(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Text(
                      'Could not load complaints: ${snapshot.error}',
                      style: AppTextStyles.bodySecondary,
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final items = snapshot.data!;
                  if (items.isEmpty) {
                    return Text(
                      'You have not submitted any complaints yet.',
                      style: AppTextStyles.bodySecondary,
                    );
                  }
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

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        child: ProfileCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.title,
                      style: AppTextStyles.cardTitle.copyWith(fontSize: 13),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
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
              const SizedBox(height: 8),
              Text(
                'Request #${item.id}  •  ${item.category}',
                style: AppTextStyles.meta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
