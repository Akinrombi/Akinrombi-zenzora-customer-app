import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../services/customer_data_service.dart';
import '../../services/supabase_service.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Good evening 👋', style: TextStyle(fontSize: 13, color: AppColors.muted)),
          Text('Lekki, Lagos', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        ]),
        actions: [IconButton(onPressed: () => context.go('/profile'), icon: const Icon(Icons.person_outline))],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Your food don land.', style: theme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('What are you craving today?', style: theme.bodyMedium?.copyWith(color: AppColors.muted)),
          const SizedBox(height: 18),
          const TextField(decoration: InputDecoration(hintText: 'Search meals, stores and groceries', prefixIcon: Icon(Icons.search))),
          const SizedBox(height: 24),
          const Text('Vibe Picks', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          SizedBox(
            height: 124,
            child: ListView(scrollDirection: Axis.horizontal, children: const [
              _Pick(Icons.restaurant, 'Local favourites', 'Naija classics'),
              SizedBox(width: 12),
              _Pick(Icons.local_pizza, 'Quick bites', 'Small chops & more'),
              SizedBox(width: 12),
              _Pick(Icons.shopping_bag, 'Daily needs', 'Groceries & essentials'),
            ]),
          ),
          const SizedBox(height: 24),
          const Text('Categories', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          const Wrap(spacing: 10, runSpacing: 10, children: [
            Chip(label: Text('Meals')), Chip(label: Text('Groceries')),
            Chip(label: Text('Drinks')), Chip(label: Text('Ride')),
          ]),
          const SizedBox(height: 24),
          Card(
            color: AppColors.mint,
            child: const ListTile(
              title: Text('Friday Drop 🔥', style: TextStyle(color: AppColors.darkGreen, fontWeight: FontWeight.w800)),
              subtitle: Text('Big flavour. Better prices.', style: TextStyle(color: AppColors.darkGreen)),
              trailing: Icon(Icons.local_fire_department, color: AppColors.darkGreen, size: 32),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Squad Order', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  const Text('Bring your people. Everyone adds their own food.'),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.green,
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () {},
                      child: const Text('Start a squad order'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text('Near You', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          if (SupabaseService.isConfigured)
            FutureBuilder<List<Map<String, dynamic>>>(
              future: CustomerDataService.fetchStores(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()));
                }
                if (snapshot.hasError) {
                  return const Text('Stores could not load right now.', style: TextStyle(color: AppColors.muted));
                }
                final stores = snapshot.data ?? [];
                if (stores.isEmpty) {
                  return const Text('No stores are accepting orders right now.', style: TextStyle(color: AppColors.muted));
                }
                return Column(
                  children: stores.map((store) => Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: const CircleAvatar(backgroundColor: AppColors.mint, child: Icon(Icons.storefront, color: AppColors.darkGreen)),
                      title: Text(store['store_name']?.toString() ?? 'Zenzora store'),
                      subtitle: Text(store['address']?.toString() ?? ''),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  )).toList(),
                );
              },
            )
          else
            const Text('Connect Supabase to load live stores.', style: TextStyle(color: AppColors.muted)),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'Activity'),
          NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), label: 'Wallet'),
          NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
        ],
        onDestinationSelected: (index) {
          if (index == 2) context.go('/wallet');
          if (index == 3) context.go('/profile');
        },
      ),
    );
  }
}

class _Pick extends StatelessWidget {
  const _Pick(this.icon, this.title, this.subtitle);
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 190,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.green, size: 24),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(subtitle, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            ]),
          ],
        ),
      ),
    ),
  );
}
