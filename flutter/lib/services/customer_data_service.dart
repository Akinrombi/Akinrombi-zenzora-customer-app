import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_service.dart';

class CustomerDataService {
  CustomerDataService._();

  static SupabaseClient get _client {
    final client = SupabaseService.client;
    if (client == null) throw StateError('Supabase is not configured.');
    return client;
  }

  static Future<void> saveCustomerProfile(User user, {String? fullName, String? phone}) async {
    final existing = await _client
        .from('customer_profiles')
        .select('full_name, phone')
        .eq('id', user.id)
        .maybeSingle();
    final metadata = user.userMetadata ?? {};
    await _client.from('customer_profiles').upsert({
      'id': user.id,
      'full_name': fullName ?? metadata['full_name'] ?? metadata['name'] ?? existing?['full_name'],
      'email': user.email,
      'phone': phone ?? metadata['phone'] ?? existing?['phone'],
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'id');
  }

  static Future<Map<String, dynamic>?> fetchCustomerProfile() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    return _client.from('customer_profiles')
        .select('id, full_name, email, phone, avatar_url, created_at')
        .eq('id', user.id).maybeSingle();
  }

  static Future<List<Map<String, dynamic>>> fetchStores() async {
    final result = await _client.from('customer_vendors')
        .select('id, store_name, address, is_open, accepting_orders, store_logo_url, store_type')
        .eq('accepting_orders', true).order('store_name');
    return List<Map<String, dynamic>>.from(result);
  }

  static Future<Map<String, dynamic>?> fetchStore(String vendorId) async {
    return _client.from('customer_vendors')
        .select('id, store_name, address, is_open, accepting_orders, store_logo_url, store_type, phone, open_time, close_time')
        .eq('id', vendorId).maybeSingle();
  }

  static Future<List<Map<String, dynamic>>> fetchMenuItems(String vendorId) async {
    final result = await _client.from('menu_items')
        .select('id, vendor_id, category, name, price, in_stock, description, image_url, product_type, department')
        .eq('vendor_id', vendorId).eq('in_stock', true).order('category').order('name');
    return List<Map<String, dynamic>>.from(result);
  }

  static Future<Map<String, dynamic>?> fetchWallet() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    return _client.from('customer_wallets').select('balance, updated_at')
        .eq('user_id', user.id).maybeSingle();
  }

  static Future<List<Map<String, dynamic>>> fetchWalletTransactions() async {
    final user = _client.auth.currentUser;
    if (user == null) return [];
    final result = await _client.from('customer_wallet_transactions')
        .select('id, transaction_type, amount, reference, description, metadata, created_at')
        .eq('user_id', user.id).order('created_at', ascending: false).limit(30);
    return List<Map<String, dynamic>>.from(result);
  }

  static Future<List<Map<String, dynamic>>> fetchOrders() async {
    final user = _client.auth.currentUser;
    if (user == null) return [];
    final result = await _client.from('orders')
        .select('id, order_number, status, total, delivery_fee, created_at, vendor_id')
        .eq('customer_id', user.id).order('created_at', ascending: false).limit(20);
    return List<Map<String, dynamic>>.from(result);
  }

  static Future<Map<String, dynamic>?> fetchRewards() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    return _client.from('user_rewards')
        .select('coins_balance, current_streak, longest_streak, free_delivery_coupons, discount_1000_coupons')
        .eq('user_id', user.id).maybeSingle();
  }
}
