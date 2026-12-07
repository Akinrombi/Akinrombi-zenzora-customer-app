import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../services/customer_data_service.dart';
import '../../services/supabase_service.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My Profile')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      FutureBuilder<Map<String, dynamic>?>(
        future: CustomerDataService.fetchCustomerProfile(),
        builder: (context, snapshot) {
          final profile = snapshot.data;
          final user = SupabaseService.currentUser;
          final metadata = user?.userMetadata ?? {};
          final name = (profile?['full_name'] ?? metadata['full_name'] ?? metadata['name'] ?? '')
              .toString().trim();
          final email = profile?['email']?.toString() ?? user?.email ?? '';
          final avatar = profile?['avatar_url']?.toString() ?? metadata['avatar_url']?.toString();
          return Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.mint,
                backgroundImage: avatar != null && avatar.isNotEmpty ? NetworkImage(avatar) : null,
                child: avatar == null || avatar.isEmpty
                    ? const Icon(Icons.person, color: AppColors.darkGreen)
                    : null,
              ),
              title: Text(
                name.isNotEmpty ? name : 'Your Zenzora account',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(email),
              trailing: IconButton(
                tooltip: 'Refresh profile',
                onPressed: () => context.go('/profile'),
                icon: const Icon(Icons.refresh),
              ),
            ),
          );
        },
      ),
      const SizedBox(height: 16),
      FutureBuilder<Map<String, dynamic>?>(
        future: CustomerDataService.fetchRewards(),
        builder: (context, snapshot) {
          final rewards = snapshot.data;
          return Card(
            child: ListTile(
              leading: const Icon(Icons.local_fire_department, color: AppColors.green, size: 30),
              title: const Text('Your rewards'),
              subtitle: Text(
                '${rewards?['current_streak'] ?? 0} day streak  •  ${rewards?['coins_balance'] ?? 0} Z Coins',
              ),
            ),
          );
        },
      ),
      const SizedBox(height: 16),
      _tile(Icons.receipt_long_outlined, 'Activity', () {}),
      _tile(Icons.account_balance_wallet_outlined, 'Wallet', () => context.go('/wallet')),
      _tile(Icons.location_on_outlined, 'Saved addresses', () {}),
      _tile(Icons.payment_outlined, 'Payment methods', () {}),
      _tile(Icons.notifications_none, 'Notifications', () {}),
      _tile(Icons.settings_outlined, 'Settings', () {}),
      _tile(Icons.support_agent, 'Help & support', () {}),
      _tile(Icons.logout, 'Sign out', () async {
        await SupabaseService.client?.auth.signOut();
        if (context.mounted) context.go('/auth');
      }),
    ]),
  );

  static Widget _tile(IconData icon, String title, VoidCallback tap) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
    leading: CircleAvatar(
      radius: 18,
      backgroundColor: AppColors.green.withOpacity(.14),
      child: Icon(icon, color: AppColors.green, size: 20),
    ),
    title: Text(title),
    trailing: const Icon(Icons.chevron_right),
    onTap: tap,
  );
}
