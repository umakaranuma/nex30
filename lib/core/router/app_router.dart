import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/login_screen.dart';
import '../../features/auth/otp_screen.dart';
import '../../features/auth/password_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/goals/goal_detail_screen.dart';
import '../../features/goals/goals_screen.dart';
import '../../features/goals/new_goal_screen.dart';
import '../../features/home/home_shell.dart';
import '../../features/paywall/paywall_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/progress/progress_screen.dart';
import '../../features/today/today_screen.dart';
import '../../state/app_controller.dart';

/// No sign-in wall: a first launch goes straight to creating a goal.
final routerProvider = Provider<GoRouter>((ref) {
  final data = ref.read(appProvider);
  final firstRun =
      data.goals.isEmpty && !ref.read(appProvider.notifier).onboardingDone;

  final router = GoRouter(
    initialLocation: firstRun ? '/new' : '/today',
    routes: [
      GoRoute(path: '/new', builder: (_, _) => const NewGoalScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (_, state) => RegisterScreen(
          email: state.extra as String? ?? '',
          reset: state.uri.queryParameters['reset'] == 'true',
        ),
      ),
      GoRoute(
        path: '/password',
        redirect: (_, state) => state.extra is String ? null : '/login',
        builder: (_, state) => PasswordScreen(email: state.extra! as String),
      ),
      GoRoute(
        path: '/otp',
        redirect: (_, state) => state.extra is String ? null : '/login',
        builder: (_, state) => OtpScreen(
          email: state.extra! as String,
          reset: state.uri.queryParameters['reset'] == 'true',
        ),
      ),
      GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
      GoRoute(path: '/paywall', builder: (_, _) => const PaywallScreen()),
      GoRoute(
        path: '/goal/:id',
        builder: (_, state) =>
            GoalDetailScreen(goalId: state.pathParameters['id']!),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => HomeShell(shell: shell),
        branches: [
          for (final (path, screen) in const [
            ('/today', TodayScreen()),
            ('/goals', GoalsScreen()),
            ('/progress', ProgressScreen()),
          ])
            StatefulShellBranch(
              routes: [GoRoute(path: path, builder: (_, _) => screen)],
            ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
