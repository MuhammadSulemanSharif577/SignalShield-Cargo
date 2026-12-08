import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/routes/route_names.dart';
import '../../authentication/viewmodels/auth_viewmodel.dart';
import '../driver_journeys.dart';
import '../journey_sharing_controller.dart';

class DriverJourneysView extends ConsumerStatefulWidget {
  const DriverJourneysView({super.key});

  @override
  ConsumerState<DriverJourneysView> createState() => _DriverJourneysViewState();
}

class _DriverJourneysViewState extends ConsumerState<DriverJourneysView> {
  bool _busy = false;
  String? _error;

  Future<void> _perform(DriverJourney journey, DriverJourneyAction? action) async {
    if (_busy) return;
    final driverId = ref.read(authViewModelProvider).valueOrNull?.driverId;
    if (driverId == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (action == DriverJourneyAction.complete) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Confirm delivery?'),
            content: Text('This completes ${journey.route} and ends location sharing.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Go back')),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirm delivery')),
            ],
          ),
        );
        if (!mounted || confirmed != true) return;
      } else {
        // Permission checks do not collect GPS before the server starts the journey.
        await ref.read(journeyLocationServiceProvider).checkLocationPermission();
        if (!mounted) return;
      }
      if (ref.read(authViewModelProvider).valueOrNull?.driverId != driverId) return;
      final sharing = ref.read(journeySharingProvider.notifier);
      final accountGeneration = sharing.accountGeneration;
      if (action != null) {
        await ref.read(driverJourneyServiceProvider).transition(journey.id, action, driverId: driverId);
        if (mounted) ref.invalidate(driverAssignmentsProvider);
      }
      if (action == DriverJourneyAction.complete) {
        sharing.stopForJourney(journey.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Delivery confirmed. Journey completed.')));
        }
      } else {
        // The shared controller rechecks the assignment with the current session
        // even if the driver has navigated away from this screen.
        await sharing.share(journey.id, accountGeneration: accountGeneration);
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _stopCard(String label, DriverJourneyStop stop) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label · ${stop.name}', style: Theme.of(context).textTheme.titleSmall),
        Text(stop.address),
        SelectableText('${stop.lat}, ${stop.lng}'),
        if (stop.instructions.isNotEmpty) Text(stop.instructions),
        OutlinedButton.icon(
          icon: const Icon(Icons.directions),
          label: Text('Navigate to ${label.toLowerCase()}'),
          onPressed: () async {
            try {
              if (await launchUrl(stop.directions, mode: LaunchMode.externalApplication)) return;
            } catch (_) {
              // The driver can still copy the exact coordinates.
            }
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Could not open directions. Copy the coordinates into your navigation app.')),
            );
          },
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final assignments = ref.watch(driverAssignmentsProvider);
    final sharing = ref.watch(journeySharingProvider);
    ref.listen(journeySharingProvider.select((state) => state.journeyId), (before, after) {
      if (before != null && after == null) ref.invalidate(driverAssignmentsProvider);
    });
    final journeys = assignments.valueOrNull?.journeys ?? const <DriverJourney>[];
    final offline = assignments.valueOrNull?.offline ?? false;
    final hasOngoing = journeys.any((journey) => journey.isOngoing);
    return RefreshIndicator(
      onRefresh: () async {
        try {
          ref.invalidate(driverAssignmentsProvider);
          await ref.read(driverAssignmentsProvider.future);
        } catch (_) {
          // The provider's error state is shown below.
        }
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Assigned journeys', style: Theme.of(context).textTheme.titleLarge),
              IconButton(
                tooltip: 'Refresh assignments',
                onPressed: _busy ? null : () => ref.invalidate(driverAssignmentsProvider),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const Text('Navigate to pickup first. Start after pickup to share your location while the app is open. Confirm delivery to end sharing.'),
          if (offline)
            const Text('Offline: showing saved stops. Refresh online before starting or completing a journey.'),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          const SizedBox(height: 16),
          if (assignments.isLoading && !assignments.hasValue)
            const Center(child: CircularProgressIndicator())
          else if (assignments.hasError)
            Text('Could not load assignments: ${assignments.error}')
          else if (journeys.isEmpty)
            const Text('No journeys assigned. Pull down to refresh after dispatch assigns one.')
          else
            for (final journey in journeys)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(journey.route, style: Theme.of(context).textTheme.titleMedium),
                      Text('${journey.vehicle} · ${journey.status}'),
                      if (!journey.hasStops)
                        const Text('Pickup and delivery locations are not set. Contact dispatch.'),
                      if (journey.pickup case final DriverJourneyStop pickup) _stopCard('Pickup', pickup),
                      if (journey.delivery case final DriverJourneyStop delivery) _stopCard('Delivery', delivery),
                      if (journey.hasStops)
                        OutlinedButton.icon(
                          onPressed: () => context.go(RouteNames.liveTracking, extra: journey),
                          icon: const Icon(Icons.map_outlined),
                          label: const Text('View stops on offline map'),
                        ),
                      if (journey.isScheduled) ...[
                        Text('Planned: ${MaterialLocalizations.of(context).formatCompactDate(journey.plannedAt.toLocal())} '
                            '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(journey.plannedAt.toLocal()))}'),
                        FilledButton(
                          onPressed: _busy || offline || hasOngoing || !journey.hasStops ? null : () => _perform(journey, DriverJourneyAction.start),
                          child: const Text('Start journey'),
                        ),
                      ],
                      if (journey.isOngoing) ...[
                        Text(sharing.journeyId == journey.id
                            ? sharing.message ?? 'Preparing sharing…'
                            : 'Location sharing is off on this device.'),
                        Wrap(
                          spacing: 8,
                          children: [
                            if (sharing.journeyId != journey.id)
                               OutlinedButton(onPressed: _busy || offline ? null : () => _perform(journey, null), child: const Text('Resume location sharing')),
                             if (!journey.hasStops)
                               OutlinedButton(onPressed: _busy ? null : () => context.go(RouteNames.liveTracking), child: const Text('Open map')),
                             FilledButton(onPressed: _busy || offline ? null : () => _perform(journey, DriverJourneyAction.complete), child: const Text('Confirm delivery')),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
