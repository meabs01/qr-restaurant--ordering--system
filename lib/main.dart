import 'package:flutter/material.dart';
import 'dart:async';

void main() {
  runApp(const MelodianApp());
}

// --- App Theme & Constants ---
class AppColors {
  static const Color primary = Color(0xFFFF6600);
  static const Color bgLight = Color(0xFFF4F6F9);
  static const Color textDark = Color(0xFF222222);
  static const Color textLight = Color(0xFF777777);
  static const Color border = Color(0xFFEEEEEE);
}

class MelodianApp extends StatelessWidget {
  const MelodianApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Melodian Prototype',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: AppColors.primary,
        scaffoldBackgroundColor: Colors.white,
        fontFamily: '-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif',
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          elevation: 0,
          iconTheme: IconThemeData(color: AppColors.textDark),
        ),
      ),
      home: const SplashScreen(),
    );
  }
}

// --- Reusable Widgets ---
class BrandLogo extends StatelessWidget {
  final double fontSize;
  final Color textColor;
  const BrandLogo({super.key, this.fontSize = 22, this.textColor = AppColors.textDark});

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w800, fontStyle: FontStyle.italic, color: textColor),
        children: const [
          TextSpan(text: 'M', style: TextStyle(color: AppColors.primary)),
          TextSpan(text: 'elodian'),
        ],
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;
  const PrimaryButton({super.key, required this.text, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 0,
        ),
        onPressed: onPressed,
        child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
      ),
    );
  }
}

// --- Screen 0: Splash Screen ---
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Timer(const Duration(seconds: 2, milliseconds: 500), () {
      if (!mounted) {
        return;
      }
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
    });
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.primary,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            BrandLogo(fontSize: 48, textColor: Colors.white),
            SizedBox(height: 40),
            CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(Colors.white)),
          ],
        ),
      ),
    );
  }
}

// --- Screen 1: Login Screen ---
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const BrandLogo(), centerTitle: true),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Welcome Back', textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('Login to continue ordering food seamlessly', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textLight)),
            const SizedBox(height: 40),
            
            const Text('Email Address', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textLight)),
            const SizedBox(height: 8),
            TextField(
              decoration: InputDecoration(
                hintText: 'Enter your email',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.border)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              ),
            ),
            const SizedBox(height: 20),
            
            const Text('Password', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textLight)),
            const SizedBox(height: 8),
            TextField(
              obscureText: true,
              decoration: InputDecoration(
                hintText: 'Enter your password',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.border)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              ),
            ),
            const SizedBox(height: 30),
            
            PrimaryButton(text: 'Login', onPressed: () {
              Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const ScanScreen()));
            }),
            
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text("Don't have an account? ", style: TextStyle(color: AppColors.textLight)),
                GestureDetector(
                  onTap: () {},
                  child: const Text("Sign up", style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }
}

// --- Screen 2: Scan to Order ---
class ScanScreen extends StatelessWidget {
  const ScanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1E1E28),
      body: Stack(
        children: [
          // Background Image (Darkened)
          Container(
            decoration: BoxDecoration(
              image: DecorationImage(
                image: const NetworkImage('https://images.unsplash.com/photo-1555396273-367ea4eb4db5?auto=format&fit=crop&w=400&q=80'),
                fit: BoxFit.cover,
                colorFilter: ColorFilter.mode(Colors.black.withValues(alpha: 0.7), BlendMode.darken),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  const SizedBox(height: 40),
                  const Text('Scan to Order', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  
                  // Scanner Box
                  Container(
                    width: 240, height: 240,
                    decoration: BoxDecoration(border: Border.all(color: Colors.white54, width: 2, style: BorderStyle.solid)),
                    alignment: Alignment.center,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                      child: Image.network('https://api.qrserver.com/v1/create-qr-code/?size=140x140&data=Melodian&color=000000&bgcolor=ffffff', width: 140, height: 140),
                    ),
                  ),
                  const SizedBox(height: 30),
                  
                  const Text('Scan the QR code on the table to view\nthe menu.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.5)),
                  const Spacer(),
                  
                  PrimaryButton(text: 'Scan QR Code', onPressed: () {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const MenuScreen()));
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --- Screen 3: Menu Screen ---
class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.menu), onPressed: () {}),
         title: const BrandLogo(),
       centerTitle: true,
        actions: [
          IconButton(icon: const Icon(Icons.shopping_cart_outlined), onPressed: () {
            Navigator.push(context, MaterialPageRoute(builder: (_) => const CartScreen()));
          }),
        ],
      ),
      body: Column(
        children: [
          const Text('Table 12', style: TextStyle(color: AppColors.textLight, fontSize: 15)),
          const SizedBox(height: 10),
          
          // Tabs
          Container(
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildTab('Recommended', isActive: true),
                _buildTab('Starters'),
                _buildTab('Mains'),
                _buildTab('Drinks'),
              ],
            ),
          ),
          
          // Menu Items
          Expanded(
            child: ListView(
              children: [
                _buildMenuItem(context, 'Cheeseburger', 'Juicy beef patty with melted cheese', '\$8.99', 'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=150&q=80'),
                _buildMenuItem(context, 'Margherita Pizza', 'Classic tomato, mozzarella & basil.', '\$10.99', 'https://images.unsplash.com/photo-1513104890138-7c749659a591?auto=format&fit=crop&w=150&q=80'),
                _buildMenuItem(context, 'Chicken Wings', 'Spicy glazed wings', '\$6.50', 'https://images.unsplash.com/photo-1527477396000-e27163b481c2?auto=format&fit=crop&w=150&q=80'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTab(String title, {bool isActive = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0),
      child: Text(
        title,
        style: TextStyle(
          color: isActive ? AppColors.primary : AppColors.textLight,
          fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    );
  }

  Widget _buildMenuItem(BuildContext context, String title, String desc, String price, String imgUrl) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
      child: Row(
        children: [
          ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(imgUrl, width: 70, height: 70, fit: BoxFit.cover)),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                const SizedBox(height: 4),
                Text(desc, style: const TextStyle(color: AppColors.textLight, fontSize: 13)),
                const SizedBox(height: 8),
                Text(price, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              ],
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              elevation: 0,
            ),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CartScreen())),
            child: const Text('Add', style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }
}

// --- Screen 4: Cart Screen ---
class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const BrandLogo(), centerTitle: true),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Text('Your Order', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          Expanded(
            child: ListView(
              children: [
                _buildCartItem('Cheeseburger', 'Juicy beef patty with melted cheese.', '\$8.99', 'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=100&q=80'),
                _buildCartItem('Margherita Pizza', 'Classic tomato, mozzarella & basil.', '\$10.99', 'https://images.unsplash.com/photo-1513104890138-7c749659a591?auto=format&fit=crop&w=100&q=80'),
                _buildCartItem('Coca-Cola', null, '\$2.50', 'https://images.unsplash.com/photo-1622483767028-3f66f32aef97?auto=format&fit=crop&w=100&q=80'),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                _buildTotalRow('Subtotal', '\$22.48'),
                const SizedBox(height: 12),
                _buildTotalRow('Tip', '\$1.80'),
                const SizedBox(height: 15),
                _buildTotalRow('Grand Total', '\$24.28', isGrand: true),
                const SizedBox(height: 20),
                PrimaryButton(text: 'Proceed to Payment', onPressed: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const PaymentScreen()));
                }),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildCartItem(String title, String? desc, String price, String imgUrl) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      child: Row(
        children: [
          ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(imgUrl, width: 50, height: 50, fit: BoxFit.cover)),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                if (desc != null) ...[
                  const SizedBox(height: 4),
                  Text(desc, style: const TextStyle(color: AppColors.textLight, fontSize: 13)),
                ]
              ],
            ),
          ),
          Text(price, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        ],
      ),
    );
  }

  Widget _buildTotalRow(String label, String value, {bool isGrand = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: isGrand ? AppColors.textDark : AppColors.textLight, fontSize: isGrand ? 18 : 15, fontWeight: isGrand ? FontWeight.bold : FontWeight.normal)),
        Text(value, style: TextStyle(color: AppColors.textDark, fontSize: isGrand ? 18 : 15, fontWeight: isGrand ? FontWeight.bold : FontWeight.normal)),
      ],
    );
  }
}

// --- Screen 5: Payment Screen ---
class PaymentScreen extends StatelessWidget {
  const PaymentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const BrandLogo(), centerTitle: true),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Text('Payment', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(top: 10),
              children: [
                _buildPaymentMethod(Icons.phone_iphone, 'Apple Pay', false),
                _buildPaymentMethod(Icons.credit_card, 'Credit / Debit Card', true),
                _buildPaymentMethod(Icons.account_balance_wallet_outlined, 'PayPal', false),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: const [Text('Total', style: TextStyle(color: AppColors.textLight, fontSize: 15)), Text('\$24.28', style: TextStyle(fontSize: 15))]),
                const SizedBox(height: 12),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: const [Text('Tip:', style: TextStyle(color: AppColors.textLight, fontSize: 15)), Text('\$2.00', style: TextStyle(fontSize: 15))]),
                const SizedBox(height: 15),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: const [Text('Grand Total', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)), Text('\$26.28', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18))]),
                const SizedBox(height: 20),
                PrimaryButton(text: 'Confirm & Pay', onPressed: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const StatusScreen()));
                }),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildPaymentMethod(IconData icon, String title, bool isSelected) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        border: Border.all(color: isSelected ? AppColors.primary : AppColors.border, width: 1.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, color: isSelected ? AppColors.primary : AppColors.textLight),
              const SizedBox(width: 12),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            ],
          ),
          const Icon(Icons.chevron_right, color: Colors.grey),
        ],
      ),
    );
  }
}

// --- Screen 6: Status Screen ---
class StatusScreen extends StatefulWidget {
  const StatusScreen({super.key});

  @override
  State<StatusScreen> createState() => _StatusScreenState();
}

class _StatusScreenState extends State<StatusScreen> {
  @override
  void initState() {
    super.initState();
    // Simulate food prep time then auto-navigate to Complete
    Timer(const Duration(seconds: 3, milliseconds: 500), () {
      if(mounted) {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const CompleteScreen()));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const BrandLogo(), centerTitle: true),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              const Text('Order Status', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 30),
              Container(
                width: 200, height: 200,
                decoration: const BoxDecoration(color: Color(0xFFFDF0E6), shape: BoxShape.circle),
                alignment: Alignment.center,
                child: const Text('👨‍🍳', style: TextStyle(fontSize: 80)),
              ),
              const SizedBox(height: 30),
              const Text('Preparing Your Order!', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              const Text('Your food is being freshly prepared. Please wait\na moment...', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textLight, height: 1.5)),
              const SizedBox(height: 40),
              
              // Custom Stepper
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildStep('Order Received', true),
                  _buildLine(true),
                  _buildStep('Being Prepared', true),
                  _buildLine(false),
                  _buildStep('Out for Delivery', false),
                ],
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStep(String label, bool isActive) {
    return Column(
      children: [
        Container(
          width: 30, height: 30,
          decoration: BoxDecoration(color: isActive ? Colors.green : AppColors.border, shape: BoxShape.circle),
          child: isActive ? const Icon(Icons.check, color: Colors.white, size: 16) : null,
        ),
        const SizedBox(height: 8),
        Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textLight, fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _buildLine(bool isActive) {
    return Container(
      width: 50, height: 3,
      margin: const EdgeInsets.only(bottom: 20),
      color: isActive ? Colors.green : AppColors.border,
    );
  }
}

// --- Screen 7: Complete Screen ---
class CompleteScreen extends StatelessWidget {
  const CompleteScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const BrandLogo(), centerTitle: true, automaticallyImplyLeading: false),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 100, height: 100,
                    decoration: const BoxDecoration(color: Colors.green, shape: BoxShape.circle),
                    child: const Icon(Icons.check, color: Colors.white, size: 50),
                  ),
                  const SizedBox(height: 30),
                  const Text('Order Complete!', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  const Text('Thank you! Your order has been placed.', style: TextStyle(color: AppColors.textLight)),
                  
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 30),
                    child: Divider(color: AppColors.border),
                  ),
                  
                  const Text('Order #1537', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  RichText(
                    text: const TextSpan(
                      style: TextStyle(color: AppColors.textDark, fontSize: 14),
                      children: [
                        TextSpan(text: 'Estimated Pickup: ', style: TextStyle(color: AppColors.textLight)),
                        TextSpan(text: '7:15 PM', style: TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                  )
                ],
              ),
            ),
            
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF444C56), padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () {},
                    child: const Text('Track Order', style: TextStyle(color: Colors.white, fontSize: 15)),
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary, padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () {
                      Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const ScanScreen()), (route) => false);
                    },
                    child: const Text('Back to Home', style: TextStyle(color: Colors.white, fontSize: 15)),
                  ),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }
}
