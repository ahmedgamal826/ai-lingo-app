import 'package:ai_lingo_user_app/features/auth/models/app_user.dart';
import 'package:ai_lingo_user_app/features/auth/services/auth_services.dart';
import 'package:ai_lingo_user_app/features/auth/views/en_level_selection.dart';
import 'package:ai_lingo_user_app/features/home/views/main_shell_view.dart';
import 'package:ai_lingo_user_app/features/profile/services/profile_storge.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// Decides where the app goes after the splash.
class StartupRouter {
  StartupRouter._();

  /// - not logged in                      -> null  (continue with Onboarding / Login)
  /// - logged in, level already chosen    -> MainShellView
  /// - logged in, level not chosen yet    -> LevelSelectionScreen
  static Future<Widget?> resolve() async {
    if (FirebaseAuth.instance.currentUser == null) return null;

    // 1) The level saved on this device.
    var hasLevel = await ProfileStorage.hasLevel();

    // 2) Nothing local (new device / cleared data): ask Firestore, but never
    //    keep the user waiting more than a few seconds.
    if (!hasLevel) {
      try {
        final AppUser? appUser = await AuthService.instance
            .currentAppUser()
            .timeout(const Duration(seconds: 5));
        if (appUser != null) {
          await ProfileStorage.saveUser(appUser);
          hasLevel = appUser.levelCode != null;
        }
      } catch (_) {
        // offline / slow: fall through and ask for the level
      }
    }

    return hasLevel ? const MainShellView() : const LevelSelectionScreen();
  }
}
