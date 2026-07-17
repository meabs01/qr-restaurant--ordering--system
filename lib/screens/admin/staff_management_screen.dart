import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../services/api_client.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/melodian_toast.dart';

/// Admin staff management — waiters + dispatchers, with create / toggle.
/// Rendered as a body inside the AdminDashboard shell (no AppBar here; the
/// Waiters/Dispatchers switch is an inline TabBar).
class StaffManagementScreen extends StatefulWidget {
  const StaffManagementScreen({super.key});
  @override
  State<StaffManagementScreen> createState() => _StaffManagementScreenState();
}

class _StaffManagementScreenState extends State<StaffManagementScreen> {
  late final ApiClient _api;
  List<Map<String, dynamic>> _users = [];
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _api = context.read<ApiClient>();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final res = await _api.get('/api/admin/users');
      _users = (res['users'] as List).cast<Map<String, dynamic>>();
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final waiters = _users.where((u) => u['role'] == 'waiter').toList();
    final dispatchers = _users.where((u) => u['role'] == 'dispatcher').toList();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: const Color(0xFFF6F7F9),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Row(
                children: [
                  const Text('Staff',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textDark)),
                  const Spacer(),
                  Text('${_users.length}',
                      style: const TextStyle(color: AppColors.textLight)),
                ],
              ),
            ),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const TabBar(
                indicatorSize: TabBarIndicatorSize.tab,
                dividerHeight: 0,
                indicator: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.all(Radius.circular(10)),
                ),
                labelColor: AppColors.primary,
                unselectedLabelColor: AppColors.textLight,
                tabs: [
                  Tab(text: 'Waiters'),
                  Tab(text: 'Dispatchers'),
                ],
              ),
            ),
            Expanded(
              child: _isLoading && _users.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null && _users.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(_error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.red)),
                          ),
                        )
                      : TabBarView(
                          children: [
                            _StaffList(
                                api: _api,
                                role: 'waiter',
                                users: waiters,
                                onChanged: _refresh),
                            _StaffList(
                                api: _api,
                                role: 'dispatcher',
                                users: dispatchers,
                                onChanged: _refresh),
                          ],
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StaffList extends StatelessWidget {
  const _StaffList({
    required this.api,
    required this.role,
    required this.users,
    required this.onChanged,
  });
  final ApiClient api;
  final String role;
  final List<Map<String, dynamic>> users;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      body: RefreshIndicator(
        onRefresh: onChanged,
        child: users.isEmpty
            ? ListView(
                children: [
                  const SizedBox(height: 40),
                  EmptyState(
                    icon: role == 'waiter'
                        ? Icons.room_service_outlined
                        : Icons.delivery_dining_outlined,
                    title: 'No ${role}s yet',
                    subtitle: role == 'waiter'
                        ? 'Add waiters customers can pick at checkout.'
                        : 'Add dispatchers to enable delivery orders.',
                  ),
                ],
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                itemCount: users.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final u = users[i];
                  final active = u['isActive'] as bool? ?? true;
                  return Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    elevation: 0,
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      leading: CircleAvatar(
                        backgroundColor:
                            AppColors.primary.withValues(alpha: 0.12),
                        child: Icon(
                          role == 'waiter'
                              ? Icons.room_service
                              : Icons.delivery_dining,
                          color: AppColors.primary,
                        ),
                      ),
                      title: Text(u['fullName'] as String? ?? '—'),
                      subtitle: Text(
                        '${u['email'] ?? '—'}'
                        '${role == 'waiter' ? "  •  ${u['waiterStatus'] ?? 'offline'}" : ""}'
                        '${role == 'dispatcher' ? "  •  ${u['availability'] ?? 'offline'}" : ""}',
                      ),
                      trailing: IconButton(
                        icon: Icon(
                          active ? Icons.toggle_on : Icons.toggle_off,
                          color: active ? AppColors.primary : Colors.grey,
                          size: 32,
                        ),
                        onPressed: () async {
                  try {
                    await api.patch(
                        '/api/admin/users/${u['id']}/active',
                        body: {'isActive': !active});
                    if (!context.mounted) return;
                    await onChanged();
                    if (!context.mounted) return;
                    showMelodianToast(
                      context,
                      active ? 'Staff deactivated' : 'Staff activated',
                      type: ToastType.success,
                    );
                  } catch (e) {
                    if (context.mounted) {
                      showMelodianToast(context, '$e', type: ToastType.error);
                    }
                  }
                },
                      ),
                    ),
                  );
                },
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text('Add $role'),
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.white,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          builder: (_) => Padding(
            padding:
                EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
            child: _CreateStaffSheet(
                api: api, role: role, onCreated: onChanged),
          ),
        ),
      ),
    );
  }
}

class _CreateStaffSheet extends StatefulWidget {
  const _CreateStaffSheet({
    required this.api,
    required this.role,
    required this.onCreated,
  });
  final ApiClient api;
  final String role;
  final Future<void> Function() onCreated;

  @override
  State<_CreateStaffSheet> createState() => _CreateStaffSheetState();
}

class _CreateStaffSheetState extends State<_CreateStaffSheet> {
  final _fullName = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _vehicle = TextEditingController(text: 'motorcycle');
  final _baseRate = TextEditingController(text: '300');
  final _perKmRate = TextEditingController(text: '100');
  final _avgMins = TextEditingController(text: '30');
  bool _saving = false;
  String? _initialPassword;

  @override
  void dispose() {
    _fullName.dispose();
    _email.dispose();
    _phone.dispose();
    _vehicle.dispose();
    _baseRate.dispose();
    _perKmRate.dispose();
    _avgMins.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _fullName.text.trim();
    if (name.isEmpty) {
      showMelodianToast(context, 'Full name is required',
          type: ToastType.warning);
      return;
    }
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      showMelodianToast(context, 'Enter a valid email for this staff member',
          type: ToastType.warning);
      return;
    }
    setState(() => _saving = true);
    try {
      final body = <String, dynamic>{
        'role': widget.role,
        'fullName': name,
        'email': email,
        if (_phone.text.trim().isNotEmpty) 'phone': _phone.text.trim(),
      };
      if (widget.role == 'dispatcher') {
        final vehicle = _vehicle.text.trim().toLowerCase();
        if (!['bicycle', 'motorcycle', 'car'].contains(vehicle)) {
          showMelodianToast(context,
              'Vehicle must be bicycle, motorcycle, or car',
              type: ToastType.warning);
          if (mounted) setState(() => _saving = false);
          return;
        }
        body['vehicleType'] = vehicle;
        body['baseRate'] = double.tryParse(_baseRate.text.trim()) ?? 0;
        body['perKmRate'] = double.tryParse(_perKmRate.text.trim()) ?? 0;
        body['avgDeliveryMinutes'] = int.tryParse(_avgMins.text.trim()) ?? 30;
      }
      final res = await widget.api.post('/api/admin/users', body: body);
      setState(() => _initialPassword = res['initialPassword'] as String?);
      await widget.onCreated();
      if (!mounted) return;
      showMelodianToast(context, '${widget.role} account created',
          type: ToastType.success);
    } catch (e) {
      if (mounted) {
        showMelodianToast(context, '$e', type: ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _copyPassword() async {
    final pw = _initialPassword;
    if (pw == null) return;
    await Clipboard.setData(ClipboardData(text: pw));
    if (!mounted) return;
    showMelodianToast(context, 'Password copied to clipboard',
        type: ToastType.success);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2)),
            ),
          ),
          if (_initialPassword != null) ...[
            const Icon(Icons.check_circle, color: Colors.green, size: 48),
            const SizedBox(height: 8),
            const Text('Staff account created',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 18)),
            const SizedBox(height: 12),
            const Text(
                'Share this initial password securely. It will not be shown again.',
                textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(_initialPassword!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _copyPassword,
                    icon: const Icon(Icons.copy, size: 18),
                    label: const Text('Copy'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Done'),
                  ),
                ),
              ],
            ),
          ] else ...[
            Text('Add ${widget.role}',
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            TextField(
                controller: _fullName,
                decoration: const InputDecoration(labelText: 'Full name')),
            const SizedBox(height: 8),
            TextField(
                controller: _email,
                decoration:
                    const InputDecoration(labelText: 'Email (optional)')),
            const SizedBox(height: 8),
            TextField(
                controller: _phone,
                decoration: const InputDecoration(labelText: 'Phone')),
            if (widget.role == 'dispatcher') ...[
              const SizedBox(height: 8),
              TextField(
                controller: _vehicle,
                decoration: const InputDecoration(
                    labelText: 'Vehicle (bicycle|motorcycle|car)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _baseRate,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Base rate (₦)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _perKmRate,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration:
                    const InputDecoration(labelText: 'Per-km rate (₦)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _avgMins,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'Avg delivery minutes'),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving…' : 'Create'),
            ),
          ],
        ],
      ),
    );
  }
}