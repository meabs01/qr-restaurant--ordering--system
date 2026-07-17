import 'package:flutter/material.dart';

import 'order_tracker_screen.dart';

/// Public order tracker (locked-in spec §5). Anyone with the `MLD-XXXX`
/// tracker code — customer, friend, admin — can view the live status without
/// signing in. No JWT is involved; the backend's public `/track/:code`
/// endpoint returns only a status subset (no customer info).
class PublicTrackerScreen extends StatefulWidget {
  const PublicTrackerScreen({super.key, this.initialCode});
  final String? initialCode;

  @override
  State<PublicTrackerScreen> createState() => _PublicTrackerScreenState();
}

class _PublicTrackerScreenState extends State<PublicTrackerScreen> {
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialCode != null) _controller.text = widget.initialCode!;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _track() {
    final code = _controller.text.trim().toUpperCase();
    if (code.isEmpty) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => OrderTrackerScreen(
        orderId: '',
        publicMode: true,
        trackerCode: code,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Track an order')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            const Icon(Icons.qr_code_scanner, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            const Text(
              'Enter your tracker code',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            const Text(
              'Find it on your receipt or order confirmation (looks like MLD-XXXX).',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _controller,
              textCapitalization: TextCapitalization.characters,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 3),
              decoration: const InputDecoration(
                hintText: 'MLD-XXXX',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.search),
              ),
              onSubmitted: (_) => _track(),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _track,
              icon: const Icon(Icons.track_changes),
              label: const Text('Track order'),
            ),
          ],
        ),
      ),
    );
  }
}
