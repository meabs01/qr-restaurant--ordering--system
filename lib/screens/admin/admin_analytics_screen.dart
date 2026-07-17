import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../services/api_client.dart';
import '../../widgets/empty_state.dart';

/// Admin dashboard: revenue / order counts and a low-stock warning panel.
/// Pulls `GET /api/admin/analytics` (adminInsights router is mounted at
/// /api/admin, so its `/analytics` handler lives at /api/admin/analytics).
/// Rendered as a body inside the AdminDashboard shell (no AppBar here — the
/// shell owns the shared header).
class AdminAnalyticsScreen extends StatefulWidget {
  const AdminAnalyticsScreen({super.key});
  @override
  State<AdminAnalyticsScreen> createState() => _AdminAnalyticsScreenState();
}

class _AdminAnalyticsScreenState extends State<AdminAnalyticsScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _data = await context.read<ApiClient>().get('/api/admin/analytics');
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading && _data == null
            ? const Center(child: CircularProgressIndicator())
            : _error != null && _data == null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 8),
                        FilledButton(onPressed: _load, child: const Text('Retry')),
                      ],
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                    children: [
                      Text('Overview',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textDark,
                          )),
                      const SizedBox(height: 12),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        childAspectRatio: 1.6,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        children: [
                          _MetricCard(
                            label: 'Total revenue',
                            value: '₦${((_data?['totalRevenue'] as num?) ?? 0).toStringAsFixed(2)}',
                            color: Colors.green,
                            icon: Icons.attach_money,
                          ),
                          _MetricCard(
                            label: 'Orders today',
                            value: '${(_data?['todayCount'] as num?) ?? 0}',
                            color: Colors.blue,
                            icon: Icons.today,
                          ),
                          _MetricCard(
                            label: 'In progress',
                            value: '${(_data?['inProgressCount'] as num?) ?? 0}',
                            color: Colors.orange,
                            icon: Icons.hourglass_bottom,
                          ),
                          _MetricCard(
                            label: 'All-time orders',
                            value: '${(_data?['allCount'] as num?) ?? 0}',
                            color: Colors.purple,
                            icon: Icons.list_alt,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      const Text('Low stock',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      _LowStockList(items: _lowStock),
                    ],
                  ),
      ),
    );
  }

  List<Map<String, dynamic>> get _lowStock {
    final raw = _data?['lowStock'];
    if (raw is! List) return const [];
    return raw.cast<Map<String, dynamic>>();
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: color.withValues(alpha: 0.10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(children: [
              Icon(icon, color: color),
              const SizedBox(width: 6),
              Expanded(child: Text(label, style: TextStyle(color: color))),
            ]),
            const SizedBox(height: 8),
            Text(value,
                style: const TextStyle(
                    fontSize: 22, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}

class _LowStockList extends StatelessWidget {
  const _LowStockList({required this.items});
  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 8),
        child: EmptyState(
          icon: Icons.verified,
          title: 'Stock looks healthy',
          subtitle: 'No items are at or below their low-stock threshold.',
        ),
      );
    }
    return Card(
      child: Column(
        children: [
          for (final m in items)
            ListTile(
              leading: const Icon(Icons.warning_amber, color: Colors.orange),
              title: Text(m['name'] as String? ?? '—'),
              subtitle: Text(
                  'Threshold: ${m['lowStockThreshold']}  •  Stock: ${m['stock']}'),
            ),
        ],
      ),
    );
  }
}