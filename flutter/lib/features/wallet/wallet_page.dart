import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class WalletPage extends StatelessWidget {
  const WalletPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Wallet')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(color: AppColors.darkGreen, child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
              Text('Available balance', style: TextStyle(color: Colors.white70)),
              SizedBox(height: 8),
              Text('₦ ••••••', style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800)),
              SizedBox(height: 18),
              Text('Balance is hidden in this starter screen', style: TextStyle(color: Colors.white70)),
            ]),
          )),
          const SizedBox(height: 22),
          const Text('Recent transactions', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          const Card(child: ListTile(
            leading: Icon(Icons.receipt_long, color: AppColors.green),
            title: Text('Your transactions will appear here'),
            subtitle: Text('Connected securely to your Zenzora wallet after sign-in.'),
          )),
        ],
      ),
    );
  }
}
