import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CartItem {
  const CartItem({required this.id,required this.vendorId,required this.vendorName,required this.name,required this.price,required this.quantity, this.imageUrl});
  final String id,vendorId,vendorName,name;
  final double price;
  final int quantity;
  final String? imageUrl;
  CartItem copyWith({int? quantity})=>CartItem(id:id,vendorId:vendorId,vendorName:vendorName,name:name,price:price,quantity:quantity??this.quantity,imageUrl:imageUrl);
  Map<String,dynamic> toJson()=>{'id':id,'vendorId':vendorId,'vendorName':vendorName,'name':name,'price':price,'quantity':quantity,'imageUrl':imageUrl};
  factory CartItem.fromJson(Map<String,dynamic> j)=>CartItem(id:j['id'],vendorId:j['vendorId'],vendorName:j['vendorName'],name:j['name'],price:(j['price'] as num).toDouble(),quantity:j['quantity'],imageUrl:j['imageUrl']);
}

class CartStore {
  CartStore._();
  static final ValueNotifier<List<CartItem>> items=ValueNotifier([]);
  static bool _loaded=false;
  static Future<void>? _loading;
  static String? promoCode;
  static Future<void> load() {
    if (_loaded) return Future<void>.value();
    return _loading ??= _loadFromStorage();
  }
  static Future<void> _loadFromStorage() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString('zenzora_cart_v1');
      if (raw != null) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is List) {
            items.value = decoded.whereType<Map>()
                .map((entry) => CartItem.fromJson(Map<String, dynamic>.from(entry)))
                .toList();
          }
        } catch (error) {
          debugPrint('Saved cart could not be decoded: $error');
          items.value = [];
        }
      }
      promoCode = preferences.getString('zenzora_cart_promo_v1');
    } catch (error, stackTrace) {
      debugPrint('Saved cart could not be loaded: $error');
      debugPrintStack(stackTrace: stackTrace);
      items.value = [];
      promoCode = null;
    } finally {
      _loaded = true;
      _loading = null;
    }
  }
  static Future<void> _save() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString('zenzora_cart_v1',jsonEncode(items.value.map((e)=>e.toJson()).toList()));
      if(promoCode==null){await preferences.remove('zenzora_cart_promo_v1');}else{await preferences.setString('zenzora_cart_promo_v1',promoCode!);}
    } catch (error, stackTrace) {
      debugPrint('Cart could not be saved: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }
  static int get count=>items.value.fold(0,(s,e)=>s+e.quantity);
  static double get subtotal=>items.value.fold(0,(s,e)=>s+e.price*e.quantity);
  static String? get vendorId=>items.value.isEmpty?null:items.value.first.vendorId;
  static Future<void> add({required String id,required String vendorId,required String vendorName,required String name,required double price,String? imageUrl}) async {
    await load();
    if(items.value.isNotEmpty && CartStore.vendorId!=vendorId) throw StateError('Your basket contains items from another store. Clear your basket before ordering from this store.');
    final next=[...items.value];
    final i=next.indexWhere((e)=>e.id==id);
    if(i>=0)next[i]=next[i].copyWith(quantity:next[i].quantity+1);
    else next.add(CartItem(id:id,vendorId:vendorId,vendorName:vendorName,name:name,price:price,quantity:1,imageUrl:imageUrl));
    items.value=next; await _save();
  }
  static Future<void> change(String id,int delta) async {
    await load();
    final next=[...items.value];final i=next.indexWhere((e)=>e.id==id);if(i<0)return;
    final q=next[i].quantity+delta;if(q<=0)next.removeAt(i);else next[i]=next[i].copyWith(quantity:q);
    items.value=next;if(next.isEmpty)promoCode=null;await _save();
  }
  static Future<void> setPromoCode(String? code) async {await load();promoCode=code;await _save();}
  static Future<void> clear() async {await load();items.value=[];promoCode=null;await _save();}
}
