
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../../authentication/viewmodels/auth_viewmodel.dart';
import '../../liveTracking/views/driver_journeys_view.dart';
import '../widgets/dashboard_widgets.dart';

class DashboardView extends ConsumerStatefulWidget {
  const DashboardView({super.key, this.openJourneys = false});

  final bool openJourneys;

  @override
  ConsumerState<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends ConsumerState<DashboardView> {
  late int _selectedIndex = widget.openJourneys ? 1 : 0;
  bool _isLoggingOut = false;

  final List<String> _bottomTitles = [
    'Home',
    'Journeys',
    'History',
    'Profile',
  ];

  void _selectBottomTab(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  void _openDrawerPage(String page) {
    Navigator.pop(context);
    _navigateToPage(page);
  }

  void _navigateToPage(String page) {
    switch (page) {
      case 'Home':
        _selectBottomTab(0);
        break;
      case 'Journeys':
        _selectBottomTab(1);
        break;
      case 'Journey History':
        _selectBottomTab(2);
        break;
      case 'Profile & Settings':
        _selectBottomTab(3);
        break;
      case 'Live Tracking':
        context.go(RouteNames.liveTracking);
        break;
      case 'GNSS Anomaly Replay':
        context.go(RouteNames.gnssAnomalyReplay);
        break;
      case 'GNSS Dataset Collection':
        context.go(RouteNames.gnssMeasurements);
        break;
      default:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$page screen will be connected later.'),
            duration: const Duration(seconds: 1),
          ),
        );
    }
  }

  Future<void> _handleLogout() async {
    if (_isLoggingOut) return;

    setState(() {
      _isLoggingOut = true;
    });

    try {
      await ref.read(authViewModelProvider.notifier).signOut();

      if (!mounted) return;

      context.go(RouteNames.login);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoggingOut = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Logout could not be completed. Please try again.'),
        ),
      );
    }
  }

  void _showLogoutConfirmation() {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          titlePadding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          title: const Text(
            'Logout',
            style: TextStyle(color: AppColors.text),
          ),
          content: const Text(
            'Are you sure you want to log out?',
            style: TextStyle(color: AppColors.muted),
          ),
          actions: [
            TextButton(
              onPressed: _isLoggingOut
                  ? null
                  : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: _isLoggingOut
                  ? null
                  : () {
                Navigator.pop(dialogContext);
                _handleLogout();
              },
              child: _isLoggingOut
                  ? const SizedBox(
                height: 18,
                width: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
                  : const Text(
                'Logout',
                style: TextStyle(
                  color: AppColors.error,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHomeDashboard(double screenWidth) {
    final horizontalPadding =
    (screenWidth * 0.045).clamp(14.0, 32.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenHeight = constraints.maxHeight;
        final sectionSpacing = screenHeight < 650 ? 15.0 : 22.0;

        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: screenHeight < 650 ? 12 : 20,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DashboardHeader(onLogout: _handleLogout),

                  SizedBox(height: sectionSpacing),

                  LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;

                      final crossAxisCount = width >= 850
                          ? 4
                          : width >= 500
                          ? 4
                          : 2;

                      final cardRatio = width >= 850
                          ? 1.55
                          : width >= 500
                          ? 1.35
                          : 1.15;

                      return GridView.count(
                        crossAxisCount: crossAxisCount,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: cardRatio,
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

                  SizedBox(height: sectionSpacing),

                  _buildDeviceConnectionCard(),

                  SizedBox(height: sectionSpacing * 0.8),

                  const SignalHealthCard(),

                  SizedBox(height: sectionSpacing * 0.8),

                  const JourneyProgressCard(),

                  SizedBox(height: sectionSpacing * 0.8),

                  SpoofingAlertCard(
                    onTap: () => _openDrawerPage('Security Alerts'),
                  ),

                  SizedBox(height: sectionSpacing),

                  _buildQuickAccessSection(
                    title: 'Reports',
                    subtitle: 'Report and review technical issues',
                    icon: Icons.report_outlined,
                    items: const [
                      _QuickAccessItemData(
                        title: 'GNSS Dataset Collection',
                        subtitle: 'Collect phone GNSS research data',
                        icon: Icons.sensors_rounded,
                        destination: 'GNSS Dataset Collection',
                      ),
                      _QuickAccessItemData(
                        title: 'GNSS Anomaly Replay',
                        subtitle: 'Review recorded GNSS anomaly analysis',
                        icon: Icons.radar_rounded,
                        destination: 'GNSS Anomaly Replay',
                      ),
                    ],
                  ),

                  SizedBox(height: sectionSpacing),

                  _buildQuickAccessSection(
                    title: 'Journey History',
                    subtitle: 'Review your previous journeys',
                    icon: Icons.history,
                    items: const [
                      _QuickAccessItemData(
                        title: 'Previous Journeys',
                        subtitle: 'Completed trips and route records',
                        icon: Icons.route_outlined,
                        destination: 'Journey History',
                      ),
                      _QuickAccessItemData(
                        title: 'Journey Records',
                        subtitle: 'Signal data and journey summaries',
                        icon: Icons.description_outlined,
                        destination: 'Journey History',
                      ),
                    ],
                  ),

                  SizedBox(height: sectionSpacing),

                  RecentActivityCard(
                    onSeeAll: () => _selectBottomTab(2),
                  ),

                  const SizedBox(height: 15),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDeviceConnectionCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.usb_rounded, color: AppColors.primaryLight),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Device Connection',
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildStatusRow(
            icon: Icons.radio,
            title: 'RTL-SDR Blog V4',
            status: 'Disconnected',
            statusColor: AppColors.error,
          ),
          const Divider(color: AppColors.border, height: 22),
          _buildStatusRow(
            icon: Icons.sensors,
            title: 'GNSS Signal Collection',
            status: 'Inactive',
            statusColor: AppColors.muted,
          ),
          const Divider(color: AppColors.border, height: 22),
          _buildStatusRow(
            icon: Icons.wifi,
            title: 'Internet Connection',
            status: 'Connected',
            statusColor: AppColors.success,
          ),
          const Divider(color: AppColors.border, height: 22),
          _buildStatusRow(
            icon: Icons.sync,
            title: 'Data Synchronization',
            status: 'Synced',
            statusColor: AppColors.success,
          ),
        ],
      ),
    );
  }

  Widget _buildStatusRow({
    required IconData icon,
    required String title,
    required String status,
    required Color statusColor,
  }) {
    return Row(
      children: [
        Icon(icon, color: AppColors.muted, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 13,
            ),
          ),
        ),
        Flexible(
          child: Text(
            status,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: statusColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickAccessSection({
    required String title,
    required String subtitle,
    required IconData icon,
    required List<_QuickAccessItemData> items,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primaryLight),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...items.map(
            (item) => Material(
              type: MaterialType.transparency,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(item.icon, color: AppColors.primaryLight),
                title: Text(
                  item.title,
                  style: const TextStyle(color: AppColors.text, fontSize: 14),
                ),
                subtitle: Text(
                  item.subtitle,
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                trailing: const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: AppColors.muted,
                ),
                onTap: () => _navigateToPage(item.destination),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaceholderScreen(String title, IconData icon) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 60,
              color: AppColors.primaryLight,
            ),
            const SizedBox(height: 20),
            Text(
              title,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'This module will be connected soon.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _getSelectedScreen(double screenWidth) {
    switch (_selectedIndex) {
      case 0:
        return _buildHomeDashboard(screenWidth);
      case 1:
        return const DriverJourneysView();
      case 2:
        return _buildPlaceholderScreen('Journey History', Icons.history);
      case 3:
        return _buildPlaceholderScreen(
          'Profile & Settings',
          Icons.person_outline,
        );
      default:
        return _buildHomeDashboard(screenWidth);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      drawer: Drawer(
        backgroundColor: AppColors.surface,
        child: SafeArea(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 24,
                ),
                decoration: const BoxDecoration(
                  color: AppColors.surfaceAlt,
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.local_shipping_outlined,
                      size: 38,
                      color: AppColors.primaryLight,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'SignalShield Cargo',
                      style: TextStyle(
                        color: AppColors.text,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Secure Your Journey. Protect Your Signals.',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  children: [
                    _drawerItem(
                      icon: Icons.home_outlined,
                      title: 'Home',
                      onTap: () => _openDrawerPage('Home'),
                    ),
                    _drawerItem(
                      icon: Icons.route_outlined,
                      title: 'Journeys',
                      onTap: () => _openDrawerPage('Journeys'),
                    ),
                    _drawerItem(
                      icon: Icons.location_on_outlined,
                      title: 'Live Tracking',
                      onTap: () => _openDrawerPage('Live Tracking'),
                    ),
                    _drawerItem(
                      icon: Icons.shield_outlined,
                      title: 'Security Alerts',
                      onTap: () => _openDrawerPage('Security Alerts'),
                    ),
                    _drawerItem(
                      icon: Icons.report_outlined,
                      title: 'Incident Reports',
                      onTap: () => _openDrawerPage('Incident Reports'),
                    ),
                    _drawerItem(
                      icon: Icons.history,
                      title: 'Journey History',
                      onTap: () => _openDrawerPage('Journey History'),
                    ),
                    _drawerItem(
                      icon: Icons.person_outline,
                      title: 'Profile & Settings',
                      onTap: () => _openDrawerPage('Profile & Settings'),
                    ),
                    _drawerItem(
                      icon: Icons.sensors_rounded,
                      title: 'GNSS Dataset Collection',
                      onTap: () {
                        Navigator.pop(context);
                        _navigateToPage('GNSS Dataset Collection');
                      },
                    ),
                    _drawerItem(
                      icon: Icons.radar_rounded,
                      title: 'GNSS Anomaly Replay',
                      onTap: () {
                        Navigator.pop(context);
                        _navigateToPage('GNSS Anomaly Replay');
                      },
                    ),
                    const Divider(color: AppColors.border),
                    _drawerItem(
                      icon: Icons.logout,
                      title: 'Logout',
                      iconColor: AppColors.error,
                      onTap: () {
                        Navigator.pop(context);
                        _showLogoutConfirmation();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.text,
        elevation: 0,
        title: Text(
          _bottomTitles[_selectedIndex],
          style: const TextStyle(
            color: AppColors.text,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
           PopupMenuButton<String>(
             tooltip: 'Account menu',
            color: AppColors.surface,
            onSelected: (value) {
              if (value == 'logout') {
                _showLogoutConfirmation();
              } else if (value == 'profile') {
                _selectBottomTab(3);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'profile',
                child: Row(
                  children: [
                    Icon(
                      Icons.person_outline,
                      color: AppColors.primaryLight,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Profile',
                      style: TextStyle(color: AppColors.text),
                    ),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, color: AppColors.error),
                    SizedBox(width: 10),
                    Text(
                      'Logout',
                      style: TextStyle(color: AppColors.text),
                    ),
                  ],
                ),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.surfaceAlt,
                  border: Border.all(
                    color: AppColors.primaryLight,
                  ),
                ),
                child: const Icon(
                  Icons.person_outline,
                  color: AppColors.primaryLight,
                  size: 20,
                ),
              ),
            ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return _getSelectedScreen(constraints.maxWidth);
        },
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primary.withValues(alpha: 0.18),
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectBottomTab,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.route_outlined),
            selectedIcon: Icon(Icons.route),
            label: 'Journeys',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _drawerItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    Color iconColor = AppColors.muted,
  }) {
    return ListTile(
      leading: Icon(icon, color: iconColor),
      title: Text(
        title,
        style: const TextStyle(
          color: AppColors.text,
          fontSize: 14,
        ),
      ),
      onTap: onTap,
    );
  }
}

class _QuickAccessItemData {
  final String title;
  final String subtitle;
  final IconData icon;
  final String destination;

  const _QuickAccessItemData({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.destination,
  });
}
