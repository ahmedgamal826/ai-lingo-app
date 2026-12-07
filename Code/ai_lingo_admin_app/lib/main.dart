import 'package:ai_lingo_admin_app/core/theme/app_colors.dart';
import 'package:ai_lingo_admin_app/features/auth/views/auth_gate_view.dart';
import 'package:ai_lingo_admin_app/firebase_options.dart';
import 'package:device_preview/device_preview.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'core/constants/app_strings.dart';
import 'features/dashboard/services/local_dashboard_service.dart';
import 'features/notifications/services/firestore_announcements_service.dart';
import 'features/notifications/viewmodels/announcements_cubit.dart';
import 'features/profile/admin_profile_feature.dart';
import 'features/quizzes/services/firestore_quizzes_service.dart';
import 'features/quizzes/viewmodels/quizzes_cubit.dart';
import 'features/quizzes/widgets/quizzes_reload_on_login.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(
    DevicePreview(
      enabled: true, // Change to !kReleaseMode for debug only
      builder: (context) => MultiBlocProvider(
        providers: [
          BlocProvider<QuizzesCubit>(
            create: (_) => QuizzesCubit(
              FirestoreQuizzesService(),
              activityLog: LocalDashboardService(),
            ),
          ),
          BlocProvider<AnnouncementsCubit>(
            create: (_) => AnnouncementsCubit(FirestoreAnnouncementsService()),
          ),
        ],
        child: const QuizzesReloadOnLogin(
          child: AdminProfileFeatureProvider(child: MyApp()),
        ),
      ),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(360, 800),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) {
        return MaterialApp(
          useInheritedMediaQuery: true,
          locale: DevicePreview.locale(context),
          builder: DevicePreview.appBuilder,
          title: AppStrings.appName,
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            scaffoldBackgroundColor: AppColors.indicatorInactive,
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.primary,
              primary: AppColors.primary,
              surface: AppColors.white,
            ),
            fontFamily: 'Roboto',
            appBarTheme: const AppBarTheme(
              backgroundColor: AppColors.white,
              foregroundColor: AppColors.textPrimary,
              elevation: 0,
            ),
          ),
          home: child,
          routes: {...adminProfileRoutes()},
        );
      },
      child: const AdminAuthGate(),
    );
  }
}
