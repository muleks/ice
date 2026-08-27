// ============================================================================
// HOME SCREEN - Farmer Dashboard
// ============================================================================
// This is the main dashboard screen that farmers see after logging in.
// It displays key information, quick actions, and recent activity.
// All font sizes are responsive for mobile, tablet, and desktop.
// ============================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:farm_gate_app/providers/providers.dart';
import 'package:farm_gate_app/views/screens/order_feed_screen.dart';
import 'package:farm_gate_app/services/socket_service.dart';
import 'package:farm_gate_app/views/screens/commitment_screen.dart';
import 'package:farm_gate_app/views/screens/settings_screen.dart';
import 'package:farm_gate_app/models/order.dart';
import 'package:farm_gate_app/models/product.dart';
import 'package:farm_gate_app/models/commitment.dart';
import 'package:farm_gate_app/utils/responsive_text.dart';
import 'package:farm_gate_app/viewmodels/order_viewmodel.dart';
import 'package:farm_gate_app/viewmodels/commitment_viewmodel.dart';
import 'package:farm_gate_app/viewmodels/product_viewmodel.dart';

class _RecentActivityItem {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final DateTime timestamp;
  final String status;

  _RecentActivityItem({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.timestamp,
    required this.status,
  });
}

// ============================================================================
// HOME SCREEN WIDGET
// ============================================================================
// Main dashboard widget that displays all farmer information and actions.
// Uses Riverpod for state management and responsive text utilities.
// ============================================================================

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

// ============================================================================
// HOME SCREEN STATE
// ============================================================================
// Manages the state of the home screen including navigation and data.
// ============================================================================

class _HomeScreenState extends ConsumerState<HomeScreen> {
  // Page controller for potential future use with tab navigation
  final PageController _pageController = PageController();
  Timer? _missionTimer;
  bool _showMission = true;

  @override
  void initState() {
    super.initState();
    _missionTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _showMission = false);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(socketServiceProvider).initialize();
    });
  }

  @override
  void dispose() {
    _missionTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  // ==========================================================================
  // BUILD METHOD - Main UI Structure
  // ==========================================================================

  @override
  Widget build(BuildContext context) {
    ref.listen<int?>(currentFarmerIdProvider, (previous, next) {
      ref.read(socketServiceProvider).updateFarmerId(next);
      ref.read(commitmentViewModelProvider.notifier).loadCommitments(farmerId: next);
      ref.read(productViewModelProvider.notifier).loadProducts(farmerId: next);
    });

    // Watch providers for real-time updates
    final farmerName = ref.watch(farmerNameProvider);
    ref.watch(currentFarmerProvider);
    // providers are watched inside the helper builders where needed
    final pendingCount = ref.watch(pendingSyncCountProvider);
    final syncStatus = ref.watch(syncStatusProvider);
    final serverBase = ref.watch(serverBaseUrlProvider);
    final isTablet = context.isTablet;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: _buildAppBar(farmerName, pendingCount, syncStatus, serverBase),
      body: RefreshIndicator(
        onRefresh: _handleRefresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.all(isTablet ? 24 : 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // SECTION 1: Welcome Card with farmer info and stats
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SizeTransition(sizeFactor: animation, child: child),
                ),
                child: _showMission
                    ? _buildWelcomeCard(farmerName)
                    : const SizedBox.shrink(key: ValueKey('mission-hidden')),
              ),
              const SizedBox(height: 20),

              // SECTION 2: Quick Actions Row (Orders, Commitments, Products, Upload)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'Quick Actions',
                  style: TextStyle(
                    fontSize: context.responsiveHeading3,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              _buildQuickStats(),
              const SizedBox(height: 24),

              // SECTION 4: Recent Activity Feed
              _buildRecentActivity(),
              const SizedBox(height: 24),

              // SECTION 5: (removed non-essential widgets to simplify UI)
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // SECTION 1: APP BAR
  // ==========================================================================
  // Top navigation bar with app title, online/offline status, sync button,
  // and profile button.
  // ==========================================================================

  PreferredSizeWidget _buildAppBar(String name, int pending, SyncStatus status, String? baseUrl) {
    return AppBar(
      automaticallyImplyLeading: false,
      title: Row(
        children: [
          // App logo image
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/images/icemark.jpg',
                width: 28,
                height: 28,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return const Icon(
                    Icons.agriculture,
                    size: 20,
                    color: Colors.white,
                  );
                },
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'FarmGate',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: context.responsiveBodyLarge,
                  ),
                ),
                if (baseUrl != null && baseUrl.isNotEmpty)
                  Text(
                    baseUrl,
                    style: TextStyle(fontSize: context.responsiveCaption, color: Colors.white70),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
              ],
            ),
          ),
        ],
      ),
      backgroundColor: Colors.green.shade700,
      foregroundColor: Colors.white,
      elevation: 0,
      actions: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: status == SyncStatus.online
                  ? Colors.green.shade400
                  : Colors.orange.shade400,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  status == SyncStatus.online ? Icons.circle : Icons.wifi_off,
                  size: 10,
                  color: Colors.white,
                ),
                const SizedBox(width: 4),
                Text(
                  status == SyncStatus.online ? 'Online' : 'Offline',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: context.responsiveCaption,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              children: [
                IconButton(
                  icon: const Icon(Icons.sync),
                  onPressed: () => _triggerSync(),
                  tooltip: 'Sync Now',
                ),
                if (pending > 0)
                  Positioned(
                    right: 4,
                    top: 4,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$pending',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 8,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.person_outline),
              onPressed: () => _navigateToSettings(),
              tooltip: 'Profile',
            ),
          ],
        ),
      ],
    );
  }

  // ==========================================================================
  // SECTION 2: WELCOME CARD
  // ==========================================================================
  // Displays personalized greeting with time of day, farmer name,
  // balance, orders count, and rating.
  // ==========================================================================

  Widget _buildWelcomeCard(String farmerName) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.green.shade800,
                Colors.green.shade600,
                Colors.green.shade400,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.green.withValues(alpha: 0.3),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Simplified: keep only the mission hero (mashamba's mission)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: _buildMissionHero(),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Builds the mission hero section
  Widget _buildMissionHero() {
    return Column(
      key: const ValueKey('mission'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "mashamba`s mission",
          style: TextStyle(
            color: Colors.white,
            fontSize: context.responsiveHeading3,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Bringing farmers together with better access, trust, and growth.',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.92),
            fontSize: context.responsiveBodyMedium,
            fontWeight: FontWeight.w500,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  // Helper builders that read providers to avoid referencing them at the
  // top of build where they may be unused.
  Widget _quickStatsCards(BuildContext context) {
    final orders = ref.watch(orderViewModelProvider);
    final commitments = ref.watch(commitmentViewModelProvider);
    final currentFarmerId = ref.watch(currentFarmerIdProvider);
    final filteredCommitments = currentFarmerId == null
        ? <Commitment>[]
        : commitments.where((c) => c.farmerId == currentFarmerId).toList();

    final isCompact = MediaQuery.of(context).size.width < 560;
    final cardWidth = isCompact ? double.infinity : (MediaQuery.of(context).size.width - 24) / 3;

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        SizedBox(
          width: cardWidth,
          child: _buildStatCard(
            title: 'Total Orders',
            value: '${orders.length}',
            icon: Icons.shopping_cart,
            color: Colors.orange,
            subtitle: '${orders.where((o) => o.status == 'NEW').length} New',
            onTap: _navigateToOrders,
          ),
        ),
        SizedBox(
          width: cardWidth,
          child: _buildStatCard(
            title: 'Commitments',
            value: '${filteredCommitments.length}',
            icon: Icons.list_alt,
            color: Colors.purple,
            subtitle: '${filteredCommitments.where((c) => c.status == 'PENDING').length} Pending',
            onTap: _navigateToCommitments,
          ),
        ),
        SizedBox(
          width: cardWidth,
          child: _buildStatCard(
            title: 'Farm Tools',
            value: 'Soon',
            icon: Icons.construction,
            color: Colors.teal,
            subtitle: 'Coming Soon',
            onTap: _showFarmToolsComingSoon,
          ),
        ),
      ],
    );
  }

  // ==========================================================================
  // SECTION 3: QUICK STATS
  // ==========================================================================
  // Displays key metrics: Total Orders, Commitments, Products
  // ==========================================================================

  Widget _buildQuickStats() {
    return _quickStatsCards(context);
  }

  /// Helper: Builds individual stat cards
  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required String subtitle,
    VoidCallback? onTap,
  }) {
    final card = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Icon with colored background
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: color,
                ),
              ),
              const Spacer(),
              // Status badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: context.responsiveCaption,
                    color: Colors.green.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Value - Responsive
          Text(
            value,
            style: TextStyle(
              fontSize: context.responsiveStatValue,
              fontWeight: FontWeight.bold,
            ),
          ),
          // Label - Responsive
          Text(
            title,
            style: TextStyle(
              fontSize: context.responsiveBodySmall,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: card,
      );
    }

    return card;
  }

  // ==========================================================================
  // SECTION 5: RECENT ACTIVITY
  // ==========================================================================
  // Shows the farmer's recent actions with status badges
  // ==========================================================================

  Widget _buildRecentActivity() {
    final orders = ref.watch(orderViewModelProvider);
    final commitments = ref.watch(commitmentViewModelProvider);
    final products = ref.watch(productViewModelProvider);
    final currentFarmerId = ref.watch(currentFarmerIdProvider);
    final filteredCommitments = currentFarmerId == null
        ? <Commitment>[]
        : commitments.where((c) => c.farmerId == currentFarmerId).toList();
    final filteredProducts = currentFarmerId == null
        ? <Product>[]
        : products.where((p) => p.farmerId == currentFarmerId).toList();

    final orderById = {for (final order in orders) order.id: order};

    final activities = <_RecentActivityItem>[
      for (final product in filteredProducts)
        _RecentActivityItem(
          icon: Icons.upload_file,
          color: Colors.blue,
          title: 'Uploaded product: ${product.cropName}',
          subtitle: '${product.quantity.toStringAsFixed(0)} ${product.unit}',
          timestamp: product.createdAt,
          status: 'Product',
        ),
      for (final commitment in filteredCommitments)
        _RecentActivityItem(
          icon: _activityIconForCommitment(commitment.status),
          color: _activityColorForCommitment(commitment.status),
          title: _activityTitleForCommitment(commitment, orderById[commitment.orderId]),
          subtitle: _activitySubtitleForCommitment(commitment, orderById[commitment.orderId]),
          timestamp: _parseDateTime(commitment.approvedAt ?? commitment.committedAt),
          status: commitment.status ?? 'Pending',
        ),
      for (final order in orders)
        _RecentActivityItem(
          icon: order.status?.toUpperCase() == 'CLOSED' ? Icons.local_shipping : Icons.shopping_bag,
          color: order.status?.toUpperCase() == 'CLOSED' ? Colors.green : Colors.purple,
          title: order.status?.toUpperCase() == 'CLOSED'
              ? 'Delivered order: ${order.productType}'
              : 'Order requested: ${order.productType}',
          subtitle: '${order.displayStatus} • ${_formatRelativeTimestamp(order.createdAt)}',
          timestamp: order.createdAt,
          status: order.status ?? 'Open',
        ),
    ];

    activities.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    final recentItems = activities.take(4).toList();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with "View All" link
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Recent Activity',
                  style: TextStyle(
                    fontSize: context.responsiveHeading3,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'View All',
                  style: TextStyle(
                    fontSize: context.responsiveBodySmall,
                    color: Colors.green,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          if (recentItems.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'No activity yet. Create a product or commit to an order to see updates here.',
                style: TextStyle(
                  fontSize: context.responsiveBodySmall,
                  color: Colors.grey[600],
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: recentItems.length,
              separatorBuilder: (context, index) => const Divider(height: 1),
              itemBuilder: (context, index) {
                return _buildActivityItem(recentItems[index]);
              },
            ),
        ],
      ),
    );
  }

  /// Helper: Builds individual activity items
  Widget _buildActivityItem(_RecentActivityItem activity) {
    final color = activity.color;
    final status = activity.status;

    return Material(
      color: Colors.transparent,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        minLeadingWidth: 40,
        horizontalTitleGap: 12,
        dense: true,
        tileColor: Colors.transparent,
        splashColor: Colors.green.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(
            activity.icon,
            size: 18,
            color: color,
          ),
        ),
        title: Text(
          activity.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: context.responsiveBodyMedium,
            fontWeight: FontWeight.w500,
          ),
        ),
        subtitle: Text(
          activity.subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: context.responsiveBodySmall,
            color: Colors.grey[500],
          ),
        ),
        trailing: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 90),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _getStatusColor(status).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              status,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: context.responsiveCaption,
                color: _getStatusColor(status),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        onTap: () {},
      ),
    );
  }

  String _activityTitleForCommitment(Commitment commitment, Order? order) {
    final status = (commitment.status ?? 'PENDING').toUpperCase();
    final label = order?.productType ?? 'Order #${commitment.orderId}';
    final quantity = commitment.quantityOffered.toStringAsFixed(0);

    if (status == 'APPROVED') {
      return 'Commitment approved for $label';
    }
    if (status == 'REJECTED' || status == 'CANCELLED') {
      return 'Commitment ${status.toLowerCase()} for $label';
    }
    return 'Committed $quantity KG to $label';
  }

  String _activitySubtitleForCommitment(Commitment commitment, Order? order) {
    final timestamp = _parseDateTime(commitment.approvedAt ?? commitment.committedAt);
    final label = order?.productType ?? 'Order #${commitment.orderId}';
    return '$label • ${_formatRelativeTimestamp(timestamp)}';
  }

  IconData _activityIconForCommitment(String? status) {
    final normalized = (status ?? 'PENDING').toUpperCase();
    if (normalized == 'APPROVED') return Icons.approval;
    if (normalized == 'REJECTED' || normalized == 'CANCELLED') return Icons.block;
    return Icons.check_circle;
  }

  Color _activityColorForCommitment(String? status) {
    final normalized = (status ?? 'PENDING').toUpperCase();
    if (normalized == 'APPROVED') return Colors.green;
    if (normalized == 'REJECTED' || normalized == 'CANCELLED') return Colors.red;
    return Colors.orange;
  }

  DateTime _parseDateTime(String? value) {
    if (value == null) return DateTime.now();
    try {
      return DateTime.parse(value);
    } catch (_) {
      return DateTime.now();
    }
  }

  String _formatRelativeTimestamp(DateTime dateTime) {
    final duration = DateTime.now().difference(dateTime);
    if (duration.inMinutes < 1) return 'just now';
    if (duration.inHours < 1) return '${duration.inMinutes}m ago';
    if (duration.inDays < 1) return '${duration.inHours}h ago';
    if (duration.inDays < 7) return '${duration.inDays}d ago';
    return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
  }

  /// Helper: Returns color based on status
  Color _getStatusColor(String status) {
    switch (status) {
      case 'Completed':
      case 'DELIVERED':
      case 'CLOSED':
        return Colors.green;
      case 'Pending':
      case 'PENDING':
        return Colors.orange;
      case 'Approved':
      case 'APPROVED':
        return Colors.blue;
      case 'Cancelled':
      case 'CANCELLED':
      case 'Rejected':
      case 'REJECTED':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  // ==========================================================================
  // SECTION 6: WEATHER & FARMING TIPS
  // ==========================================================================
  // Displays current weather and daily farming tips
  // ==========================================================================

  // Weather & Tips removed to simplify UI

  // ==========================================================================
  // SECTION 7: BOTTOM QUICK ACTIONS
  // ==========================================================================
  // 4 quick action buttons: Messages, Products, Reports, Help
  // ==========================================================================

  // ==========================================================================
  // HELPER METHODS
  // ==========================================================================

  /// Handles manual sync trigger
  void _triggerSync() {
    // Show syncing state
    ref.read(syncStatusProvider.notifier).state = SyncStatus.syncing;

    // Simulate sync process
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        // Update to online state
        ref.read(syncStatusProvider.notifier).state = SyncStatus.online;
        ref.read(pendingSyncCountProvider.notifier).state = 0;

        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Sync completed successfully!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
    });
  }

  /// Handles pull-to-refresh
  Future<void> _handleRefresh() async {
    await Future.delayed(const Duration(seconds: 1));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🔄 Refreshed successfully!'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  // ==========================================================================
  // NAVIGATION METHODS
  // ==========================================================================

  /// Navigate to Order Feed Screen
  void _navigateToOrders() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const OrderFeedScreen()),
    );
  }

  void _showFarmToolsComingSoon() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Farm tools functionality is coming soon.'),
          duration: Duration(seconds: 3),
        ),
      );
  }

  /// Navigate to Commitments Screen
  void _navigateToCommitments() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CommitmentScreen()),
    );
  }
  /// Navigate to Settings Screen
  void _navigateToSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const SettingsScreen()),
    );
  }
}

 