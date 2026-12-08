import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/default_images.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/default_image.dart';
import '../../services/customer_data_service.dart';

class WalletPage extends StatelessWidget {
  const WalletPage({super.key});

  String _money(dynamic value) {
    final number = value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '') ?? 0;
    return NumberFormat.currency(locale: 'en_NG', symbol: '₦', decimalDigits: 2).format(number);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Wallet'),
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
      actions: [IconButton(onPressed: () => context.go('/wallet'), icon: const Icon(Icons.refresh))],
    ),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      FutureBuilder<Map<String, dynamic>?>(
        future: CustomerDataService.fetchWallet(),
        builder: (context, snapshot) {
          final balance = snapshot.data?['balance'] ?? 0;
          return Card(
            color: AppColors.darkGreen,
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Available balance', style: TextStyle(color: Colors.white70)),
                const SizedBox(height: 8),
                Text(_money(balance), style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Text(
                  snapshot.hasError ? 'Could not refresh. Tap refresh to try again.' : 'Your Zenzora wallet',
                  style: const TextStyle(color: Colors.white70),
                ),
              ]),
            ),
          );
        },
      ),
      const SizedBox(height: 12),
      SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: () => context.push('/wallet/topup'), icon: const Icon(Icons.add), label: const Text('Add money'))),
      const SizedBox(height: 22),
      const Text('Recent transactions', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: CustomerDataService.fetchWalletTransactions(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(),
            ));
          }
          if (snapshot.hasError) {
            return Card(child: ListTile(
              title: const Text('Transactions could not load.'),
              subtitle: const Text('Tap refresh above to try again.'),
              trailing: IconButton(onPressed: () => context.go('/wallet'), icon: const Icon(Icons.refresh)),
            ));
          }
          final items = snapshot.data ?? [];
          if (items.isEmpty) {
            return Card(
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                const SizedBox(height: 8),
                DefaultImage(
                  imageUrl: null,
                  fallbackUrl: DefaultImages.wallet,
                  width: double.infinity,
                  height: 150,
                ),
                const ListTile(
                  title: Text('No transactions yet'),
                  subtitle: Text('Your wallet activity will appear here.'),
                ),
              ]),
            );
          }
          return Column(children: items.map((transaction) {
            final date = DateTime.tryParse(transaction['created_at']?.toString() ?? '');
            final type = transaction['transaction_type']?.toString() ?? 'Transaction';
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ExpansionTile(
                leading: const Icon(Icons.receipt_long, color: AppColors.green),
                title: Text(transaction['description']?.toString() ?? type, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(date == null ? type : DateFormat('d MMM yyyy').format(date.toLocal())),
                trailing: Text(_money(transaction['amount']), style: const TextStyle(fontWeight: FontWeight.w800)),
                children: [
                  ListTile(title: const Text('Reference'), subtitle: Text(transaction['reference']?.toString() ?? '—')),
                  ListTile(title: const Text('Transaction type'), subtitle: Text(type)),
                  ListTile(title: const Text('Time'), subtitle: Text(date == null ? '—' : DateFormat('h:mm a').format(date.toLocal()))),
                ],
              ),
            );
          }).toList());
        },
      ),
    ]),
  );
}
