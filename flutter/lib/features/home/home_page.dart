import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/default_images.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/default_image.dart';
import '../../services/customer_data_service.dart';
import '../../services/cart_store.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  DateTime? _lastBackPress;

  void _handleBack() {
    final now = DateTime.now();
    final last = _lastBackPress;
    if (last != null && now.difference(last) <= const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    _lastBackPress = now;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
        content: Text('Press back again to exit Zenzora'),
        duration: Duration(seconds: 2),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Good evening 👋', style: TextStyle(fontSize: 13, color: AppColors.muted)),
            Text('Lekki, Lagos', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ]),
          actions: [
            ValueListenableBuilder<List<CartItem>>(valueListenable: CartStore.items, builder: (context, items, _) => IconButton(onPressed: () => context.push('/cart'), icon: Badge(label: Text('${CartStore.count}'), isLabelVisible: CartStore.count > 0, child: const Icon(Icons.shopping_basket_outlined)))),
            IconButton(onPressed: () => context.push('/profile'), icon: const Icon(Icons.person_outline)),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Your food don land.', style: theme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('What are you craving today?', style: theme.bodyMedium?.copyWith(color: AppColors.muted)),
            const SizedBox(height: 18),
            TextField(readOnly: true, onTap: () => context.push('/search'), decoration: const InputDecoration(hintText: 'Search meals, stores and groceries', prefixIcon: Icon(Icons.search))),
            const SizedBox(height: 24),
            const Text('Vibe Picks', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            SizedBox(
              height: 158,
              child: ListView(scrollDirection: Axis.horizontal, children: const [
                _Pick('Local favourites', 'Naija classics', DefaultImages.shawarma),
                SizedBox(width: 12),
                _Pick('Quick bites', 'Small chops & more', DefaultImages.shawarma),
                SizedBox(width: 12),
                _Pick('Daily needs', 'Groceries & essentials', DefaultImages.groceries),
              ]),
            ),
            const SizedBox(height: 24),
            const Text('Categories', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            SizedBox(
              height: 96,
              child: ListView(scrollDirection: Axis.horizontal, children: const [
                _Category('Meals', DefaultImages.meals),
                _Category('Groceries', DefaultImages.groceries),
                _Category('Drinks', DefaultImages.drinks),
                _Category('Ride', DefaultImages.ride),
              ]),
            ),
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
                        onPressed: () => context.push('/squad-order'),
                        child: const Text('Start a squad order'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Near You', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                IconButton(tooltip: 'Refresh stores', onPressed: () => setState(() {}), icon: const Icon(Icons.refresh)),
              ],
            ),
            const SizedBox(height: 10),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: CustomerDataService.fetchStores(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: Padding(
                    padding: EdgeInsets.all(20),
                    child: CircularProgressIndicator(),
                  ));
                }
                if (snapshot.hasError) {
                  return const Card(child: ListTile(
                    leading: Icon(Icons.wifi_off, color: AppColors.muted),
                    title: Text('Stores are temporarily unavailable.'),
                    subtitle: Text('Check your connection and tap refresh.'),
                  ));
                }
                final stores = snapshot.data ?? [];
                if (stores.isEmpty) {
                  return const Card(child: ListTile(
                    title: Text('No stores are accepting orders right now.'),
                    subtitle: Text('Please check back soon.'),
                  ));
                }
                return Column(
                  children: stores.map((store) {
                    final logo = store['store_logo_url']?.toString();
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: DefaultImage(
                          imageUrl: logo,
                          fallbackUrl: DefaultImages.restaurant,
                          width: 56,
                          height: 56,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        title: Text(store['store_name']?.toString() ?? 'Zenzora store'),
                        subtitle: Text(store['address']?.toString() ?? ''),
                        trailing: const Icon(Icons.chevron_right),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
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
            if (index == 0) return;
            if (index == 1) context.push('/activity');\n            if (index == 2) context.push('/wallet');
            if (index == 3) context.push('/profile');
          },
        ),
      ),
    );
  }
}

class _Pick extends StatelessWidget {
  const _Pick(this.title, this.subtitle, this.imageUrl);
  final String title;
  final String subtitle;
  final String imageUrl;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 190,
    child: Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: DefaultImage(
            imageUrl: imageUrl,
            fallbackUrl: DefaultImages.shawarma,
            width: double.infinity,
          )),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.muted, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _Category extends StatelessWidget {
  const _Category(this.title, this.imageUrl);
  final String title;
  final String imageUrl;

  @override
  Widget build(BuildContext context) => Container(
    width: 86,
    margin: const EdgeInsets.only(right: 12),
    child: Column(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: DefaultImage(
          imageUrl: imageUrl,
          fallbackUrl: DefaultImages.meals,
          width: 64,
          height: 60,
        ),
      ),
      const SizedBox(height: 5),
      Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
    ]),
  );
}
