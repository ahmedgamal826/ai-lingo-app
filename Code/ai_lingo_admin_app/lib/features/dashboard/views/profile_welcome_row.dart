import 'package:ai_lingo_admin_app/features/dashboard/widgets/welcome_row.dart';
import 'package:flutter/material.dart';

import '../../profile/services/admin_profile_service.dart';

class ProfileWelcomeRow extends StatefulWidget {
  const ProfileWelcomeRow({
    super.key,
    required this.greeting,
    required this.subtitle,
  });

  final String greeting;
  final String subtitle;

  @override
  State<ProfileWelcomeRow> createState() => _ProfileWelcomeRowState();
}

class _ProfileWelcomeRowState extends State<ProfileWelcomeRow> {
  late Future<AdminProfile?> _profileFuture;

  @override
  void initState() {
    super.initState();

    _profileFuture = AdminProfileService.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AdminProfile?>(
      future: _profileFuture,
      builder: (context, snapshot) {
        final profile = snapshot.data;

        return WelcomeRow(
          initials: profile?.initials ?? 'A',
          title: profile == null
              ? widget.greeting
              : '${widget.greeting}, ${profile.name}',
          subtitle: widget.subtitle,
        );
      },
    );
  }
}
