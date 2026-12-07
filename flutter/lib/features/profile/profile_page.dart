import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(child: ListTile(
            leading: const CircleAvatar(backgroundColor: AppColors.mint, child: Icon(Icons.person, color: AppColors.darkGreen)),
            title: const Text('Welcome to Zenzora', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Sign in to manage your account'),
            trailing: const Icon(Icons.chevron_right),
          )),
          const SizedBox(height: 18),
          _MenuTile(icon: Icons.receipt_long_outlined, title: 'Activity', onTap: () {}),
          _MenuTile(icon: Icons.account_balance_wallet_outlined, title: 'Wallet', onTap: () => context.go('/wallet')),
          _MenuTile(icon: Icons.location_on_outlined, title: 'Saved addresses', onTap: () {}),
          _MenuTile(icon: Icons.payment_outlined, title: 'Payment methods', onTap: () {}),
          _MenuTile(icon: Icons.notifications_none, title: 'Notifications', onTap: () {}),
          _MenuTile(icon: Icons.settings_outlined, title: 'Settings', onTap: () {}),
          _MenuTile(icon: Icons.support_agent, title: 'Help & support', onTap: () {}),
          _MenuTile(icon: Icons.logout, title: 'Sign out', onTap: () {}),
        ],
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({required this.icon, required this.title, required this.onTap});
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
    leading: Icon(icon, color: AppColors.green),
    title: Text(title),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}
