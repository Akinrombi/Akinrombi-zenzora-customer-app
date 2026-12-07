import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Good evening 👋', style: TextStyle(fontSize: 13, color: AppColors.muted)),
          Text('Lekki, Lagos', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        ]),
        actions: [
          IconButton(onPressed: () {}, icon: const Icon(Icons.shopping_basket_outlined)),
          IconButton(onPressed: () {}, icon: const Icon(Icons.person_outline)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Your food don land.', style: textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('What are you craving today?', style: textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
          const SizedBox(height: 18),
          TextField(
            decoration: const InputDecoration(
              hintText: 'Search meals, stores and groceries',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 24),
          _SectionTitle(title: 'Vibe Picks', action: 'See all'),
          const SizedBox(height: 12),
          SizedBox(
            height: 118,
            child: ListView(scrollDirection: Axis.horizontal, children: const [
              _PickCard(icon: Icons.restaurant, title: 'Local favourites', subtitle: 'Naija classics'),
              SizedBox(width: 12),
              _PickCard(icon: Icons.local_pizza, title: 'Quick bites', subtitle: 'Small chops & more'),
              SizedBox(width: 12),
              _PickCard(icon: Icons.shopping_bag, title: 'Daily needs', subtitle: 'Groceries & essentials'),
            ]),
          ),
          const SizedBox(height: 24),
          _SectionTitle(title: 'Categories', action: 'Explore'),
          const SizedBox(height: 12),
          Wrap(spacing: 10, runSpacing: 10, children: const [
            _CategoryChip(label: 'Meals', icon: Icons.rice_bowl),
            _CategoryChip(label: 'Groceries', icon: Icons.local_grocery_store),
            _CategoryChip(label: 'Drinks', icon: Icons.local_drink),
            _CategoryChip(label: 'Ride', icon: Icons.directions_car),
          ]),
          const SizedBox(height: 24),
          Card(
            color: AppColors.mint,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(children: [
                const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Friday Drop 🔥', style: TextStyle(color: AppColors.darkGreen, fontWeight: FontWeight.w800, fontSize: 18)),
                  SizedBox(height: 5),
                  Text('Big flavour. Better prices.', style: TextStyle(color: AppColors.darkGreen)),
                ])),
                Icon(Icons.local_fire_department, color: AppColors.darkGreen, size: 34),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Squad Order', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                const Text('Bring your people. Everyone adds their own food.'),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.green),
                  onPressed: () {},
                  child: const Text('Start a squad order'),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle(title: 'Near You', action: 'View all'),
          const SizedBox(height: 8),
          const Text('Nearby stores will appear here when connected.', style: TextStyle(color: AppColors.muted)),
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

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.action});
  final String title;
  final String action;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      Text(action, style: const TextStyle(color: AppColors.green, fontWeight: FontWeight.w600)),
    ],
  );
}

class _PickCard extends StatelessWidget {
  const _PickCard({required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 190,
    child: Card(child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: AppColors.green, size: 26),
        const Spacer(),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        Text(subtitle, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
      ]),
    )),
  );
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.label, required this.icon});
  final String label;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Chip(
    avatar: Icon(icon, size: 18, color: AppColors.green),
    label: Text(label),
    side: BorderSide.none,
    backgroundColor: Theme.of(context).cardColor,
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
  );
}
