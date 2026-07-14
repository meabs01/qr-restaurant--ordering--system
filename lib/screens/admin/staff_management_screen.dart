import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/api_client.dart';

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
    _refresh();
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
        appBar: AppBar(
          title: const Text('Staff'),
          bottom: const TabBar(tabs: [
            Tab(text: 'Waiters'),
            Tab(text: 'Dispatchers'),
          ]),
        ),
        body: _isLoading && _users.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!))
                : TabBarView(
                    children: [
                      _StaffList(api: _api, role: 'waiter', users: waiters, onChanged: _refresh),
                      _StaffList(api: _api, role: 'dispatcher', users: dispatchers, onChanged: _refresh),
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
      body: RefreshIndicator(
        onRefresh: onChanged,
        child: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: users.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, i) {
            final u = users[i];
            return Card(
              child: ListTile(
                title: Text(u['fullName'] as String? ?? '—'),
                subtitle: Text(
                  '${u['email'] ?? '—'}'
                  '${role == 'waiter' ? "  •  ${u['waiterStatus'] ?? 'offline'}" : ""}'
                  '${role == 'dispatcher' ? "  •  ${u['availability'] ?? 'offline'}" : ""}',
                ),
                trailing: IconButton(
                  icon: Icon(
                    (u['isActive'] as bool? ?? true)
                        ? Icons.toggle_on
                        : Icons.toggle_off,
                  ),
                  onPressed: () async {
                    await api.patch('/api/admin/users/${u['id']}/active',
                        body: {'isActive': !(u['isActive'] as bool? ?? true)});
                    await onChanged();
                  },
                ),
              ),
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: Text('Add $role'),
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
            child: _CreateStaffSheet(api: api, role: role, onCreated: onChanged),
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
    if (_fullName.text.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      final body = <String, dynamic>{
        'role': widget.role,
        'fullName': _fullName.text.trim(),
        if (_email.text.trim().isNotEmpty) 'email': _email.text.trim(),
        if (_phone.text.trim().isNotEmpty) 'phone': _phone.text.trim(),
      };
      if (widget.role == 'dispatcher') {
        body['vehicleType'] = _vehicle.text.trim();
        body['baseRate'] = double.tryParse(_baseRate.text.trim()) ?? 0;
        body['perKmRate'] = double.tryParse(_perKmRate.text.trim()) ?? 0;
        body['avgDeliveryMinutes'] = int.tryParse(_avgMins.text.trim()) ?? 30;
      }
      final res = await widget.api.post('/api/admin/users', body: body);
      setState(() => _initialPassword = res['initialPassword'] as String?);
      await widget.onCreated();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_initialPassword != null) ...[
            const Icon(Icons.check_circle, color: Colors.green, size: 48),
            const SizedBox(height: 8),
            const Text('Staff account created', textAlign: TextAlign.center, style: TextStyle(fontSize: 18)),
            const SizedBox(height: 12),
            const Text('Share this initial password securely. It will not be shown again.'),
            const SizedBox(height: 8),
            SelectableText(_initialPassword!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
          ] else ...[
            Text('Add ${widget.role}',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            TextField(controller: _fullName, decoration: const InputDecoration(labelText: 'Full name')),
            const SizedBox(height: 8),
            TextField(controller: _email, decoration: const InputDecoration(labelText: 'Email (optional)')),
            const SizedBox(height: 8),
            TextField(controller: _phone, decoration: const InputDecoration(labelText: 'Phone')),
            if (widget.role == 'dispatcher') ...[
              const SizedBox(height: 8),
              TextField(
                controller: _vehicle,
                decoration: const InputDecoration(labelText: 'Vehicle (bicycle|motorcycle|car)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _baseRate,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Base rate (₦)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _perKmRate,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Per-km rate (₦)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _avgMins,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Avg delivery minutes'),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving…' : 'Create'),
            ),
          ],
        ],
      ),
    );
  }
}