import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../widgets/dashboard_widgets.dart';

class DashboardView extends StatefulWidget {
  const DashboardView({super.key});

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  int _selectedIndex = 0;

  void _onNavigationTap(int index) {
    setState(() {
      _selectedIndex = index;
    });

    // These screens will be connected to their GoRouter routes later.
    if (index != 0) {
      const screenNames = [
        'Dashboard',
        'Tracking',
        'Reports',
        'Settings',
      ];

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${screenNames[index]} screen will be connected later.',
          ),
          duration: const Duration(seconds: 1),
        ),
      );

      // Return the selected state to Dashboard until those routes exist.
      setState(() {
        _selectedIndex = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 15, 18, 25),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Header
              const DashboardHeader(),

              const SizedBox(height: 24),

              // 2. Dashboard statistics
              LayoutBuilder(
                builder: (context, constraints) {
                  final crossAxisCount =
                  constraints.maxWidth >= 500 ? 4 : 2;

                  return GridView.count(
                    crossAxisCount: crossAxisCount,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.35,
                    children: const [
                      DashboardStatCard(
                        icon: Icons.local_shipping_outlined,
                        value: '1',
                        label: 'Active Journey',
                        iconColor: AppColors.primaryLight,
                      ),
                      DashboardStatCard(
                        icon: Icons.shield_outlined,
                        value: '98%',
                        label: 'Signal Health',
                        iconColor: AppColors.success,
                      ),
                      DashboardStatCard(
                        icon: Icons.warning_amber_rounded,
                        value: '0',
                        label: 'Active Alerts',
                        iconColor: AppColors.error,
                      ),
                      DashboardStatCard(
                        icon: Icons.inventory_2_outlined,
                        value: '12.5 t',
                        label: 'Cargo Weight',
                        iconColor: AppColors.primaryLight,
                      ),
                    ],
                  );
                },
              ),

              const SizedBox(height: 22),

              // 3. Live cargo tracking
              const LiveTrackingCard(),

              const SizedBox(height: 17),

              // 4. GNSS signal health
              const SignalHealthCard(),

              const SizedBox(height: 17),

              // 5. Journey progress
              const JourneyProgressCard(),

              const SizedBox(height: 17),

              // 6. Potential spoofing alert
              const SpoofingAlertCard(),

              const SizedBox(height: 17),

              // 7. Recent activity
              const RecentActivityCard(),

              const SizedBox(height: 15),
            ],
          ),
        ),
      ),

      // Bottom navigation
      bottomNavigationBar: NavigationBar(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primary.withValues(alpha: 0.18),
        selectedIndex: _selectedIndex,
        onDestinationSelected: _onNavigationTap,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.location_on_outlined),
            selectedIcon: Icon(Icons.location_on),
            label: 'Tracking',
          ),
          NavigationDestination(
            icon: Icon(Icons.description_outlined),
            selectedIcon: Icon(Icons.description),
            label: 'Reports',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}