import 'package:ai_lingo_admin_app/features/auth/views/login_view.dart';
import 'package:ai_lingo_admin_app/firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'core/constants/app_strings.dart';
import 'features/dashboard/services/local_dashboard_service.dart';
import 'features/profile/admin_profile_feature.dart';
import 'features/profile/widgets/profile_components.dart';
import 'features/quizzes/services/firestore_quizzes_service.dart';
import 'features/quizzes/viewmodels/quizzes_cubit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(
    // The QuizzesCubit lives above MaterialApp so every screen (dashboard,
    // quizzes tab, create quiz...) can read it. Quizzes are stored in
    // Firestore, and important actions are logged to the dashboard's
    // "Recent activities".
    //
    // load() is NOT called here: the Firestore rules need a signed-in admin,
    // so it must run after a successful login.
    BlocProvider<QuizzesCubit>(
      create: (_) => QuizzesCubit(
        FirestoreQuizzesService(),
        activityLog: LocalDashboardService(),
      ),
      child: const AdminProfileFeatureProvider(child: MyApp()),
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
          title: AppStrings.appName,
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            scaffoldBackgroundColor: AdminColors.background,
            colorScheme: ColorScheme.fromSeed(
              seedColor: AdminColors.primary,
              primary: AdminColors.primary,
            ),
            fontFamily: 'Roboto',
            appBarTheme: const AppBarTheme(
              backgroundColor: Colors.white,
              foregroundColor: AdminColors.ink,
            ),
          ),
          home: child,
          routes: {...adminProfileRoutes()},
        );
      },
      child: const LoginScreen(),
    );
  }
}