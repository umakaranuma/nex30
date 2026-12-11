import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/login_screen.dart';
import '../../features/auth/otp_screen.dart';
import '../../features/auth/password_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/goals/goal_detail_screen.dart';
import '../../features/goals/my_plan_screen.dart';
import '../../features/home/home_shell.dart';
import '../../features/journey/journey_screen.dart';
import '../../features/onboarding/add_screen.dart';
import '../../features/onboarding/plan_screen.dart';
import '../../features/onboarding/setup_screen.dart';
import '../../features/onboarding/welcome_screen.dart';
import '../../features/paywall/paywall_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/progress/notes_screen.dart';
import '../../features/review/review_screen.dart';
import '../../features/today/today_screen.dart';
import '../../features/vision/vision_screen.dart';
import '../../state/app_controller.dart';

/// No sign-in wall: a first launch starts by getting to know the person.
final routerProvider = Provider<GoRouter>((ref) {
  final data = ref.read(appProvider);
  final onboardingDone = ref.read(appProvider.notifier).onboardingDone;
  final pendingEmail = ref.read(appProvider.notifier).pendingVerifiedEmail;
  final pendingNextPlan = ref.read(appProvider.notifier).pendingNextPlan;

  final router = GoRouter(
    initialLocation: pendingEmail != null
        ? pendingNextPlan
              ? '/password?next=paywall'
              : '/password'
        : onboardingDone || data.goals.isNotEmpty
        ? '/today'
        : '/welcome',
    routes: [
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: '/add', builder: (_, _) => const AddScreen()),
      GoRoute(
        path: '/plan',
        redirect: (_, state) {
          final extra = state.extra;
          return extra is List<SetupRequest> && extra.isNotEmpty
              ? null
              : '/today';
        },
        builder: (_, state) =>
            PlanScreen(requests: state.extra! as List<SetupRequest>),
      ),
      GoRoute(
        path: '/setup',
        redirect: (_, state) => state.extra is SetupRequest ? null : '/today',
        builder: (_, state) =>
            SetupScreen(request: state.extra! as SetupRequest),
      ),
      GoRoute(path: '/review', builder: (_, _) => const ReviewScreen()),
      GoRoute(path: '/notes', builder: (_, _) => const NotesScreen()),
      GoRoute(path: '/vision', builder: (_, _) => const VisionScreen()),
      GoRoute(
        path: '/login',
        builder: (_, state) => LoginScreen(
          email: state.extra is String ? state.extra! as String : '',
          nextPlan: state.uri.queryParameters['next'] == 'paywall',
        ),
      ),
      GoRoute(
        path: '/register',
        builder: (_, state) => RegisterScreen(
          email: state.extra as String? ?? '',
          reset: state.uri.queryParameters['reset'] == 'true',
          nextPlan: state.uri.queryParameters['next'] == 'paywall',
        ),
      ),
      GoRoute(
        path: '/password',
        redirect: (_, state) =>
            state.extra is String ||
                ref.read(appProvider.notifier).pendingVerifiedEmail != null
            ? null
            : '/login',
        builder: (_, state) => PasswordScreen(
          email:
              state.extra as String? ??
              ref.read(appProvider.notifier).pendingVerifiedEmail!,
          nextPlan: state.uri.queryParameters['next'] == 'paywall',
        ),
      ),
      GoRoute(
        path: '/otp',
        redirect: (_, state) => state.extra is String ? null : '/login',
        builder: (_, state) => OtpScreen(
          email: state.extra! as String,
          reset: state.uri.queryParameters['reset'] == 'true',
          nextPlan: state.uri.queryParameters['next'] == 'paywall',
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
            ('/journey', JourneyScreen()),
            ('/mine', MyPlanScreen()),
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
