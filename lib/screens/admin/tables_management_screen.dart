import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/constants/app_colors.dart';
import '../../models/people.dart';
import '../../repositories/http_table_repository.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/melodian_toast.dart';

/// Admin table management — list, create, toggle active, regenerate QR.
/// Rendered as a body inside the AdminDashboard shell (no AppBar).
class TablesManagementScreen extends StatefulWidget {
  const TablesManagementScreen({super.key});
  @override
  State<TablesManagementScreen> createState() => _TablesManagementScreenState();
}

class _TablesManagementScreenState extends State<TablesManagementScreen> {
  late final HttpTableRepository _repo;
  List<RestaurantTable> _tables = [];
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repo = context.read<HttpTableRepository>();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      _tables = await _repo.listAllForAdmin();
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _add() async {
    final controller = TextEditingController();
    final label = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add table'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Label (e.g. Table 1)'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, controller.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (label == null || label.isEmpty) return;
    try {
      await _repo.createForAdmin(label);
      await _refresh();
      if (mounted) {
        showMelodianToast(context, 'Table created', type: ToastType.success);
      }
    } catch (e) {
      if (mounted) {
        showMelodianToast(context, '$e', type: ToastType.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                const Text('Tables',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark)),
                const Spacer(),
                Text('${_tables.length}',
                    style: const TextStyle(color: AppColors.textLight)),
              ],
            ),
          ),
          Expanded(
            child: _isLoading && _tables.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : _error != null && _tables.isEmpty
                    ? _ErrorState(message: _error!, onRetry: _refresh)
                    : _tables.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 40),
                              EmptyState(
                                icon: Icons.table_restaurant_rounded,
                                title: 'No tables yet',
                                subtitle:
                                    'Create the tables your customers will scan from.',
                                actionLabel: 'Add table',
                                onAction: _add,
                              ),
                            ],
                          )
                        : RefreshIndicator(
                            onRefresh: _refresh,
                            child: ListView.separated(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 0, 16, 96),
                              itemCount: _tables.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (_, i) => _TableCard(
                                table: _tables[i],
                                onChanged: _refresh,
                              ),
                            ),
                          ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('Add table'),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ]),
        ),
      );
}

class _TableCard extends StatelessWidget {
  const _TableCard({required this.table, required this.onChanged});
  final RestaurantTable table;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<HttpTableRepository>();
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    table.label,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                Switch(
                  value: table.isActive,
                  activeThumbColor: AppColors.primary,
                  onChanged: (v) async {
                    try {
                      await repo.setActive(table.id, v);
                      await onChanged();
                      if (context.mounted) {
                        showMelodianToast(
                          context,
                          v ? 'Table enabled' : 'Table disabled',
                          type: ToastType.success,
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        showMelodianToast(context, '$e', type: ToastType.error);
                      }
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Center(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                padding: const EdgeInsets.all(8),
                child: QrImageView(
                  data: table.qrToken,
                  size: 160,
                  backgroundColor: Colors.white,
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                ),
              ),
            ),
            const SizedBox(height: 8),
            SelectableText(
              table.qrToken,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 11, fontFamily: 'monospace', color: Colors.black54),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: () async {
                    try {
                      await repo.regenerateQr(table.id);
                      await onChanged();
                      if (context.mounted) {
                        showMelodianToast(context, 'QR regenerated',
                            type: ToastType.success);
                      }
                    } catch (e) {
                      if (context.mounted) {
                        showMelodianToast(context, '$e', type: ToastType.error);
                      }
                    }
                  },
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Regenerate'),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: () async {
                    try {
                      final ok = await repo.emailQr(table.id);
                      if (context.mounted) {
                        showMelodianToast(
                          context,
                          ok ? 'Table QR Card emailed!' : 'Email request queued',
                          type: ToastType.success,
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        showMelodianToast(context, 'Failed to email QR: $e',
                            type: ToastType.error);
                      }
                    }
                  },
                  icon: const Icon(Icons.email_outlined, size: 18),
                  label: const Text('Email QR Card'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}