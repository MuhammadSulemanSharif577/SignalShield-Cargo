import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/authentication/views/login_view.dart';
import '../../features/authentication/views/change_password_view.dart';
import '../../features/authentication/viewmodels/auth_viewmodel.dart';
import '../../features/dashboard/views/dashboard_view.dart';
import '../../features/dataset_collection/views/gnss_measurement_view.dart';
import '../../features/dataset_collection/views/gnss_raw_session_history_view.dart';
import 'package:driver_app/features/gnss_analysis/views/gnss_anomaly_replay_view.dart';
import '../../features/liveTracking/views/offline_map_view.dart';
import '../../features/liveTracking/driver_journeys.dart';
import 'route_names.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: RouteNames.login,
    redirect: (context, route) {
      final auth = ref.read(authViewModelProvider);
      final user = auth.valueOrNull;
      final path = route.matchedLocation;

      if (user == null) {
        return path == RouteNames.login ? null : RouteNames.login;
      }

      if (user.mustChangePassword) {
        return path == RouteNames.changePassword
            ? null
            : RouteNames.changePassword;
      }

      return path == RouteNames.login ||
          path == RouteNames.changePassword
          ? RouteNames.dashboard
          : null;
    },
    routes: [
      GoRoute(
        path: RouteNames.changePassword,
        builder: (context, state) => const ChangePasswordView(),
      ),
      GoRoute(
        path: RouteNames.login,
        builder: (context, state) => const LoginView(),
      ),
      GoRoute(
        path: RouteNames.dashboard,
        builder: (context, state) => DashboardView(
          key: ValueKey(state.uri.queryParameters['tab']),
          openJourneys: state.uri.queryParameters['tab'] == 'journeys',
        ),
      ),
      GoRoute(
        path: RouteNames.liveTracking,
        name: RouteNames.liveTrackingName,
        builder: (context, state) => OfflineMapView(
          journey: state.extra is DriverJourney ? state.extra as DriverJourney : null,
        ),
      ),
      GoRoute(
        path: RouteNames.gnssAnomalyReplay,
        builder: (context, state) => const GnssAnomalyReplayView(),
      ),
      GoRoute(
        path: RouteNames.gnssMeasurements,
        builder: (context, state) => const GnssMeasurementView(),
      ),
      GoRoute(
        path: RouteNames.gnssRawSessionHistory,
        builder: (context, state) =>
        const GnssRawSessionHistoryView(),
      ),
    ],
  );

  ref.listen(authViewModelProvider, (_, next) => router.refresh());
  ref.onDispose(router.dispose);

  return router;
});
