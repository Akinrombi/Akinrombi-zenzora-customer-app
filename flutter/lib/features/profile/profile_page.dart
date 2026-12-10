import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../services/customer_data_service.dart';
import '../../services/supabase_service.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('My Profile'),
      leading: IconButton(
        tooltip: 'Back',
        icon: const Icon(Icons.arrow_back),
        onPressed: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/');
          }
        },
      ),
    ),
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
          final initial = name.isNotEmpty ? name.substring(0, 1).toUpperCase() : 'A';
          return Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: SizedBox(
                width: 56,
                height: 56,
                child: avatar != null && avatar.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: avatar,
                        imageBuilder: (_, imageProvider) => CircleAvatar(
                          radius: 28,
                          backgroundImage: imageProvider,
                        ),
                        placeholder: (_, __) => _InitialAvatar(initial: initial),
                        errorWidget: (_, __, ___) => _InitialAvatar(initial: initial),
                      )
                    : _InitialAvatar(initial: initial),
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
      const _VoiceUpdatesSetting(),
      const SizedBox(height: 8),
      _tile(Icons.edit_outlined, 'Edit profile', () => context.push('/profile/edit')),
      _tile(Icons.receipt_long_outlined, 'My orders', () => context.push('/activity')),
      _tile(Icons.account_balance_wallet_outlined, 'Wallet', () => context.push('/wallet')),
      _tile(Icons.location_on_outlined, 'Saved addresses', () => context.push('/addresses')),
      _tile(Icons.payment_outlined, 'Payment methods', () => context.push('/payment-methods')),
      _tile(Icons.notifications_none, 'Notifications', () => context.push('/notifications')),
      _tile(Icons.support_agent, 'Help & support', () => context.push('/help')),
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

class _InitialAvatar extends StatelessWidget {
  const _InitialAvatar({required this.initial});
  final String initial;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: 28,
    backgroundColor: AppColors.green,
    child: Text(initial, style: const TextStyle(
      color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800,
    )),
  );
}

class _VoiceUpdatesSetting extends StatefulWidget {
 const _VoiceUpdatesSetting();
 @override State<_VoiceUpdatesSetting> createState()=>_VoiceUpdatesSettingState();
}
class _VoiceUpdatesSettingState extends State<_VoiceUpdatesSetting> {
 bool enabled=true;bool loaded=false;
 @override void initState(){super.initState();SharedPreferences.getInstance().then((p){if(mounted)setState((){enabled=p.getBool('customer_voice_updates_enabled')??true;loaded=true;});});}
 @override Widget build(BuildContext context)=>Card(child:SwitchListTile(
  secondary:const Icon(Icons.record_voice_over,color:AppColors.green),
  title:const Text('Voice order updates'),
  subtitle:const Text('Hear order progress in Nigerian Pidgin'),
  value:enabled,
  onChanged:loaded?(v)async{setState(()=>enabled=v);final p=await SharedPreferences.getInstance();await p.setBool('customer_voice_updates_enabled',v);}:null,
 ));
}
