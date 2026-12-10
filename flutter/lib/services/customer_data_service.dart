import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_service.dart';

class CustomerDataService {
  CustomerDataService._();
  static SupabaseClient get _client {
    final client=SupabaseService.client;
    if(client==null)throw StateError('Supabase is not configured.');
    return client;
  }
  static Future<void> saveCustomerProfile(User user,{String? fullName,String? phone}) async {
    final existing=await _client.from('customer_profiles').select('full_name,phone').eq('id',user.id).maybeSingle();
    final metadata=user.userMetadata??{};
    await _client.from('customer_profiles').upsert({
      'id':user.id,'full_name':fullName??metadata['full_name']??metadata['name']??existing?['full_name'],
      'email':user.email,'phone':phone??metadata['phone']??existing?['phone'],
      'avatar_url':metadata['avatar_url']??metadata['picture'],'updated_at':DateTime.now().toUtc().toIso8601String(),
    },onConflict:'id');
  }
  static Future<Map<String,dynamic>?> fetchCustomerProfile() async {
    final user=_client.auth.currentUser;if(user==null)return null;
    return _client.from('customer_profiles').select('id,full_name,email,phone,avatar_url,created_at').eq('id',user.id).maybeSingle();
  }
  static Future<void> updateCustomerProfile({required String fullName,required String phone}) async {
    final user=_client.auth.currentUser;if(user==null)throw StateError('Sign in is required.');
    await _client.from('customer_profiles').update({'full_name':fullName.trim(),'phone':phone.trim(),'updated_at':DateTime.now().toUtc().toIso8601String()}).eq('id',user.id);
    await _client.auth.updateUser(UserAttributes(data:{'full_name':fullName.trim(),'name':fullName.trim(),'phone':phone.trim()}));
  }
  static Future<List<Map<String,dynamic>>> fetchStores() async {
    final result=await _client.from('customer_vendors').select('id,store_name,address,is_open,accepting_orders,store_logo_url,store_type,lat,lng,latitude,longitude').eq('accepting_orders',true).order('store_name');
    return List<Map<String,dynamic>>.from(result);
  }
  static Future<Map<String,dynamic>?> fetchStore(String vendorId) async {
    return _client.from('customer_vendors').select('id,store_name,address,is_open,accepting_orders,store_logo_url,store_type,phone,open_time,close_time,lat,lng,latitude,longitude').eq('id',vendorId).maybeSingle();
  }
  static Future<Map<String,dynamic>?> fetchMenuItem(String id) async {
    return _client.from('menu_items').select('id,vendor_id,name,price,image_url,description,category,in_stock').eq('id',id).maybeSingle();
  }
  static Future<List<Map<String,dynamic>>> fetchMenuItems(String vendorId) async {
    final result=await _client.from('menu_items').select('id,vendor_id,category,name,price,in_stock,description,image_url,product_type,department').eq('vendor_id',vendorId).eq('in_stock',true).order('category').order('name');
    return List<Map<String,dynamic>>.from(result);
  }
  static Future<List<Map<String,dynamic>>> searchMenu(String query,{String? category}) async {
    final normalized=query.trim();
    var builder=_client.from('menu_items').select('id,vendor_id,name,price,image_url,category,product_type,in_stock').eq('in_stock',true);
    if(category!=null&&category.isNotEmpty)builder=builder.eq('product_type',category);
    final raw=await builder.ilike('name','%$normalized%').limit(60);
    final rows=List<Map<String,dynamic>>.from(raw);
    final ids=rows.map((e)=>e['vendor_id'].toString()).toSet().toList();
    if(ids.isEmpty)return [];
    final stores=List<Map<String,dynamic>>.from(await _client.from('customer_vendors').select('id,store_name,accepting_orders').inFilter('id',ids));
    final byId={for(final store in stores)store['id'].toString():store};
    return rows.where((e)=>byId[e['vendor_id'].toString()]?['accepting_orders']==true).map((e)=>{...e,'store_name':byId[e['vendor_id'].toString()]?['store_name']??'Zenzora store'}).toList();
  }
  static Future<Map<String,dynamic>?> fetchWallet() async {
    final user=_client.auth.currentUser;if(user==null)return null;
    return _client.from('customer_wallets').select('balance,updated_at').eq('user_id',user.id).maybeSingle();
  }
  static Future<List<Map<String,dynamic>>> fetchWalletTransactions() async {
    final user=_client.auth.currentUser;if(user==null)return [];
    final result=await _client.from('customer_wallet_transactions').select('id,transaction_type,amount,reference,description,metadata,created_at').eq('user_id',user.id).order('created_at',ascending:false).limit(50);
    return List<Map<String,dynamic>>.from(result);
  }
  static Future<List<Map<String,dynamic>>> fetchOrders() async {
    final user=_client.auth.currentUser;if(user==null)return [];
    final result=await _client.from('orders').select('id,order_number,status,total,delivery_fee,created_at,vendor_id,payment_status').eq('customer_id',user.id).order('created_at',ascending:false).limit(50);
    return List<Map<String,dynamic>>.from(result);
  }
  static Future<Map<String,dynamic>?> fetchOrder(String id) async {
    final user=_client.auth.currentUser;if(user==null)return null;
    return _client.from('orders').select('id,order_number,status,total,delivery_fee,discount_amount,created_at,vendor_id,items,delivery_address,payment_status,payment_reference,customer_payment_method').eq('id',id).eq('customer_id',user.id).maybeSingle();
  }
  static Future<List<Map<String,dynamic>>> fetchAddresses() async {
    final user=_client.auth.currentUser;if(user==null)return [];
    return List<Map<String,dynamic>>.from(await _client.from('customer_addresses').select('id,label,address,lat,lng,is_default,created_at').eq('customer_id',user.id).order('is_default',ascending:false).order('created_at',ascending:false));
  }
  static Future<void> saveAddress({String? id,required String label,required String address,required double lat,required double lng,bool isDefault=false}) async {
    final user=_client.auth.currentUser;if(user==null)throw StateError('Sign in is required.');
    if(isDefault)await _client.from('customer_addresses').update({'is_default':false}).eq('customer_id',user.id);
    final values={'customer_id':user.id,'label':label.trim(),'address':address.trim(),'lat':lat,'lng':lng,'is_default':isDefault,'updated_at':DateTime.now().toUtc().toIso8601String()};
    if(id==null){await _client.from('customer_addresses').insert(values);}else{await _client.from('customer_addresses').update(values).eq('id',id).eq('customer_id',user.id);}
  }
  static Future<void> deleteAddress(String id) async {
    final user=_client.auth.currentUser;if(user==null)throw StateError('Sign in is required.');
    await _client.from('customer_addresses').delete().eq('id',id).eq('customer_id',user.id);
  }
  static Future<List<Map<String,dynamic>>> fetchNotifications() async {
    final user=_client.auth.currentUser;if(user==null)return [];
    return List<Map<String,dynamic>>.from(await _client.from('customer_notifications').select('id,title,message,notification_type,related_order_id,is_read,created_at').eq('customer_id',user.id).order('created_at',ascending:false).limit(50));
  }
  static Stream<List<Map<String,dynamic>>> watchNotifications() {
    final user=_client.auth.currentUser;
    if(user==null)return const Stream.empty();
    return _client.from('customer_notifications')
      .stream(primaryKey:['id'])
      .eq('customer_id',user.id)
      .map((rows){
        final sorted=List<Map<String,dynamic>>.from(rows);
        sorted.sort((a,b)=>(b['created_at']?.toString()??'').compareTo(a['created_at']?.toString()??''));
        return sorted.take(50).toList();
      });
  }
  static Future<void> markNotificationRead(String id) async {
    final user=_client.auth.currentUser;if(user==null)return;
    await _client.from('customer_notifications').update({'is_read':true}).eq('id',id).eq('customer_id',user.id);
  }
  static Future<Map<String,dynamic>?> fetchRewards() async {
    final user=_client.auth.currentUser;if(user==null)return null;
    return _client.from('user_rewards').select('coins_balance,current_streak,longest_streak,free_delivery_coupons,discount_1000_coupons').eq('user_id',user.id).maybeSingle();
  }
}
