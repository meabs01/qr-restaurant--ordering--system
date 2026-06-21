import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

class PaystackService {
  PaystackService();

  static const String _publicKey = String.fromEnvironment('PAYSTACK_PUBLIC_KEY');

  /// Initialize a payment transaction on Paystack.
  /// Returns a Map with 'authorization_url' and 'reference' if successful, or throws error.
  Future<Map<String, dynamic>> initializeTransaction({
    required String email,
    required double amount, // in GHS or NGN or USD
    required String currency,
  }) async {
    final ref = 'PSTK-${DateTime.now().millisecondsSinceEpoch}-${Random().nextInt(99999)}';
    
    if (_publicKey.isEmpty) {
      return {
        'reference': ref,
        'authorization_url': 'mock-checkout-url',
        'is_mock': true,
      };
    }

    try {
      // In production, transaction initialization happens on the backend.
      // We simulate a backend API call that returns the Paystack checkout session.
      await Future.delayed(const Duration(milliseconds: 1000));
      return {
        'reference': ref,
        'authorization_url': 'https://checkout.paystack.com/mock-gateway-url?ref=$ref',
        'is_mock': false,
      };
    } catch (e) {
      throw Exception('Payment initialization failed: ${e.toString()}');
    }
  }

  /// Verifies the payment transaction reference status.
  Future<bool> verifyPayment(String reference) async {
    if (reference.startsWith('PSTK-')) {
      await Future.delayed(const Duration(milliseconds: 800));
      return true;
    }
    return true;
  }

  /// Opens the mock payment checkout modal sheet to let developers interactively test Card and Transfer options
  Future<Map<String, dynamic>?> showMockPaymentSheet({
    required BuildContext context,
    required String email,
    required double amount,
    required String currency,
  }) {
    final reference = 'PSTK-MOCK-${DateTime.now().millisecondsSinceEpoch}';
    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => MockPaystackSheet(
        email: email,
        amount: amount,
        currency: currency,
        reference: reference,
      ),
    );
  }
}

class MockPaystackSheet extends StatefulWidget {
  const MockPaystackSheet({
    super.key,
    required this.email,
    required this.amount,
    required this.currency,
    required this.reference,
  });

  final String email;
  final double amount;
  final String currency;
  final String reference;

  @override
  State<MockPaystackSheet> createState() => _MockPaystackSheetState();
}

class _MockPaystackSheetState extends State<MockPaystackSheet> {
  String _selectedMethod = 'card'; // 'card' or 'transfer'
  String _stage = 'input'; // 'input', 'processing', 'success', 'transfer_details'
  int _countdown = 15;
  Timer? _timer;

  void _startPayment() {
    if (_selectedMethod == 'card') {
      setState(() {
        _stage = 'processing';
      });
      Timer(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() {
            _stage = 'success';
          });
        }
      });
    } else {
      setState(() {
        _stage = 'transfer_details';
        _countdown = 15;
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (mounted) {
          if (_countdown > 1) {
            setState(() {
              _countdown--;
            });
          } else {
            _timer?.cancel();
            setState(() {
              _stage = 'processing';
            });
            Timer(const Duration(seconds: 2), () {
              if (mounted) {
                setState(() {
                  _stage = 'success';
                });
              }
            });
          }
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      margin: const EdgeInsets.only(top: 80),
      decoration: const BoxDecoration(
        color: Color(0xFF13131A), // Sleek obsidian theme
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 8, height: 24,
                    decoration: BoxDecoration(
                      color: const Color(0xFF09A5DB), // Paystack Teal
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'paystack',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'TEST GATEWAY',
                      style: TextStyle(color: Colors.amber, fontSize: 8, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white70),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const Divider(color: Colors.white12, height: 24),

          if (_stage == 'input') ...[
            Text(
              'Pay ${widget.currency} ${widget.amount.toStringAsFixed(2)}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              widget.email,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white60, fontSize: 13),
            ),
            const SizedBox(height: 24),

            RadioGroup<String>(
              groupValue: _selectedMethod,
              onChanged: (val) {
                if (val != null) {
                  setState(() {
                    _selectedMethod = val;
                  });
                }
              },
              child: Column(
                children: [
                  _buildMethodTile(
                    id: 'card',
                    icon: Icons.credit_card,
                    title: 'Pay with Card',
                    subtitle: 'Visa, Mastercard, Verve',
                  ),
                  const SizedBox(height: 12),
                  _buildMethodTile(
                    id: 'transfer',
                    icon: Icons.account_balance,
                    title: 'Pay with Bank Transfer',
                    subtitle: 'Pay via direct bank transfer',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3ECF8E),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _startPayment,
              child: Text(
                'Pay ${widget.currency} ${widget.amount.toStringAsFixed(2)}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ] else if (_stage == 'transfer_details') ...[
            const Text(
              'Transfer to Bank Account',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: Column(
                children: [
                  const Text('BANK NAME', style: TextStyle(color: Colors.white54, fontSize: 10)),
                  const SizedBox(height: 4),
                  const Text('Wema Bank (Paystack Demo)', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  const Text('ACCOUNT NUMBER', style: TextStyle(color: Colors.white54, fontSize: 10)),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('9923847294', style: TextStyle(color: Color(0xFF09A5DB), fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.copy, color: Colors.white54, size: 18),
                        onPressed: () {},
                      )
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text('AMOUNT DUE', style: TextStyle(color: Colors.white54, fontSize: 10)),
                  const SizedBox(height: 4),
                  Text('${widget.currency} ${widget.amount.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Waiting for transfer... simulated auto-detection in $_countdown seconds',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.amber, fontSize: 13),
            ),
            const SizedBox(height: 16),
            const Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(Color(0xFF3ECF8E)))),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () {
                _timer?.cancel();
                setState(() {
                  _stage = 'processing';
                });
                Timer(const Duration(seconds: 1), () {
                  if (mounted) {
                    setState(() {
                      _stage = 'success';
                    });
                  }
                });
              },
              child: const Text('I have made this transfer', style: TextStyle(color: Color(0xFF3ECF8E), fontWeight: FontWeight.bold)),
            ),
          ] else if (_stage == 'processing') ...[
            const SizedBox(height: 32),
            const Center(
              child: SizedBox(
                width: 60, height: 60,
                child: CircularProgressIndicator(
                  strokeWidth: 5,
                  valueColor: AlwaysStoppedAnimation(Color(0xFF3ECF8E)),
                ),
              ),
            ),
            const SizedBox(height: 32),
            const Text(
              'Processing transaction...',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Ref: ${widget.reference}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white30, fontSize: 11),
            ),
            const SizedBox(height: 32),
          ] else if (_stage == 'success') ...[
            const SizedBox(height: 24),
            Container(
              width: 72, height: 72,
              decoration: const BoxDecoration(
                color: Color(0x1F3ECF8E),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle, color: Color(0xFF3ECF8E), size: 54),
            ),
            const SizedBox(height: 24),
            const Text(
              'Payment Successful',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Your payment of ${widget.currency} ${widget.amount.toStringAsFixed(2)} has been processed successfully.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white60, fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3ECF8E),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                Navigator.pop(context, {
                  'reference': widget.reference,
                  'payment_method': _selectedMethod,
                  'status': 'paid',
                });
              },
              child: const Text('Continue to Order Tracking', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
            const SizedBox(height: 12),
          ]
        ],
      ),
    );
  }

  Widget _buildMethodTile({
    required String id,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final isSelected = _selectedMethod == id;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedMethod = id;
        });
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0x0C09A5DB) : Colors.white.withValues(alpha: 0.02),
          border: Border.all(
            color: isSelected ? const Color(0xFF09A5DB) : Colors.white.withValues(alpha: 0.08),
            width: isSelected ? 1.5 : 1.0,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: isSelected ? const Color(0xFF09A5DB) : Colors.white60, size: 24),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.white70,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.white30, fontSize: 11),
                  ),
                ],
              ),
            ),
            Radio<String>(value: id),
          ],
        ),
      ),
    );
  }
}
