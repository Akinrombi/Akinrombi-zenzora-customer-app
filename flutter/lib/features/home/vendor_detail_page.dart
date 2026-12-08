import 'package:flutter/material.dart';

import '../../core/constants/default_images.dart';
import '../../core/widgets/default_image.dart';
import '../../services/customer_data_service.dart';
import '../../services/cart_store.dart';
import 'package:go_router/go_router.dart';

class VendorDetailPage extends StatelessWidget {
  const VendorDetailPage({super.key, required this.vendorId});

  final String vendorId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Store'), actions: [IconButton(onPressed: () => context.push('/cart'), icon: const Icon(Icons.shopping_basket_outlined))]),
      body: FutureBuilder<Map<String, dynamic>?>(
        future: CustomerDataService.fetchStore(vendorId),
        builder: (context, storeSnapshot) {
          if (storeSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final store = storeSnapshot.data;
          if (storeSnapshot.hasError || store == null) {
            return const Center(
              child: Text('This store could not be loaded. Please try again.'),
            );
          }

          final name = store['store_name']?.toString() ?? 'Zenzora store';

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DefaultImage(
                      imageUrl: store['store_logo_url']?.toString(),
                      fallbackUrl: DefaultImages.restaurant,
                      width: double.infinity,
                      height: 210,
                      borderRadius: BorderRadius.zero,
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          Text(store['address']?.toString() ?? 'Address unavailable'),
                          const SizedBox(height: 6),
                          Text(
                            store['is_open'] == true &&
                                    store['accepting_orders'] == true
                                ? 'Open • Accepting orders'
                                : 'Currently not accepting orders',
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'Menu',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: CustomerDataService.fetchMenuItems(vendorId),
                builder: (context, menuSnapshot) {
                  if (menuSnapshot.connectionState == ConnectionState.waiting) {
                    return const SliverFillRemaining(
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  if (menuSnapshot.hasError) {
                    return const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('Menu could not load. Please try again.'),
                      ),
                    );
                  }

                  final items = menuSnapshot.data ?? [];
                  if (items.isEmpty) {
                    return const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('This store has not added menu items yet.'),
                      ),
                    );
                  }

                  return SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final item = items[index];
                        return Card(
                          margin: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          child: ListTile(
                            leading: DefaultImage(
                              imageUrl: item['image_url']?.toString(),
                              fallbackUrl: DefaultImages.shawarma,
                              width: 64,
                              height: 64,
                            ),
                            title: Text(item['name']?.toString() ?? 'Menu item'),
                            subtitle: Text('₦${item['price'] ?? 0}'),
                            trailing: FilledButton(
                              onPressed: item['in_stock'] == false
                                  ? null
                                  : () {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Cart setup is not connected yet.',
                                          ),
                                        ),
                                      );
                                    },
                              child: const Text('Add'),
                            ),
                          ),
                        );
                      },
                      childCount: items.length,
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
