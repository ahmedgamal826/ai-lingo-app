import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../viewmodels/quizzes_cubit.dart';

/// Reloads the quizzes when an admin signs in.
///
/// The QuizzesCubit is created before the login screen, and Firestore only
/// lets signed-in users read quizzes, so the first load fails.
class QuizzesReloadOnLogin extends StatefulWidget {
  const QuizzesReloadOnLogin({super.key, required this.child});

  final Widget child;

  @override
  State<QuizzesReloadOnLogin> createState() => _QuizzesReloadOnLoginState();
}

class _QuizzesReloadOnLoginState extends State<QuizzesReloadOnLogin> {
  StreamSubscription<User?>? _subscription;

  @override
  void initState() {
    super.initState();
    _subscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null && mounted) {
        context.read<QuizzesCubit>().load();
      }
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}