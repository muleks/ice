import 'package:flutter/material.dart';
import 'package:farm_gate_app/utils/responsive_text.dart';
import 'package:farm_gate_app/views/screens/report_detail_screen.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  static final List<_ReportCategory> _categories = [
    _ReportCategory(
      title: 'Products',
      subtitle: 'Product performance and supply reports',
      icon: Icons.storefront,
      color: Colors.blue,
    ),
    _ReportCategory(
      title: 'Commitments',
      subtitle: 'Farmer commitment and contract summaries',
      icon: Icons.list_alt,
      color: Colors.purple,
    ),
    _ReportCategory(
      title: 'Delivered Orders',
      subtitle: 'Completed deliveries and success rate',
      icon: Icons.local_shipping,
      color: Colors.green,
    ),
    _ReportCategory(
      title: 'Canceled Orders',
      subtitle: 'Orders cancelled or returned',
      icon: Icons.cancel,
      color: Colors.red,
    ),
    _ReportCategory(
      title: 'Accounts',
      subtitle: 'Financial and account activity reports',
      icon: Icons.account_balance_wallet,
      color: Colors.teal,
    ),
    _ReportCategory(
      title: 'Improvise',
      subtitle: 'Quick recommendations and workaround insights',
      icon: Icons.lightbulb,
      color: Colors.orange,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Reports'),
        backgroundColor: Colors.green.shade700,
        foregroundColor: Colors.white,
        elevation: 1,
      ),
      body: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        itemCount: _categories.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final category = _categories[index];
          return Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: category.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(category.icon, color: category.color, size: 26),
              ),
              title: Text(
                category.title,
                style: TextStyle(
                  fontSize: context.responsiveBodyLarge,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(category.subtitle),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ReportDetailScreen(category: category.title),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _ReportCategory {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _ReportCategory({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });
}
