import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';

// ---------- Warna (samakan dengan desain Figma) ----------
const kGreen = Color(0xFF2A4A3A);
const kMint = Color(0xFFD5E9D2);
const kSoft = Color(0xFFF4F4F2);
const kLine = Color(0xFFE6E6E3);
const kMuted = Color(0xFF6C6C66);

String rp(int n) =>
    'Rp ${n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.')}';

// ---------- Model ----------
class Product {
  final int id, price, oldPrice;
  final String name, brand, city, size, cat;
  final double cond;
  final List<String> images; // alamat foto dari server
  final String seller; // nama penjual (kosong kalau tidak dikirim server)

  const Product(this.id, this.name, this.brand, this.city, this.price,
      this.oldPrice, this.size, this.cond, this.cat,
      {this.images = const [], this.seller = ''});

  factory Product.fromJson(Map<String, dynamic> j) => Product(
    j['id'] as int,
    j['name'],
    j['brand'],
    j['city'],
    (j['price'] as num).toInt(),
    (j['old_price'] as num).toInt(),
    j['size'],
    double.parse(j['cond'].toString()),
    j['category'],
    images: ((j['image_urls'] as List?) ?? const []).map((e) => e.toString()).toList(),
    seller: (j['seller'] is Map ? j['seller']['name'] : null)?.toString() ?? '',
  );

  // 9 produk awal dari seeder (id 1-9) memakai foto bawaan aplikasi.
  // Produk lain memakai foto dari server, atau huruf merek kalau belum ada foto.
  bool get hasPhoto => id >= 1 && id <= 9;
  String get image => 'assets/images/produk-${id - 1}.jpg';
  int get discount => (100 - price * 100 / oldPrice).round();
  String get condLabel => cond == 10
      ? 'BNWT'
      : cond >= 9.5
      ? 'Seperti Baru'
      : cond >= 9
      ? 'Sangat Baik'
      : 'Vintage Worn';
}

class Category {
  final int id;
  final String name;
  final String? image; // alamat foto dari server (null = pakai foto bawaan)

  Category(this.id, this.name, this.image);

  factory Category.fromJson(Map<String, dynamic> j) =>
      Category(j['id'] as int, j['name'] as String, j['image_url'] as String?);
}

String _statusLabel(String s) => switch (s) {
  'menunggu_konfirmasi' => 'Menunggu Konfirmasi',
  'diproses' => 'Diproses',
  'dikirim' => 'Dikirim',
  'selesai' => 'Selesai',
  'dibatalkan' => 'Dibatalkan',
  _ => s,
};

class Order {
  final int id, total;
  final String no, date, shop;
  final Product product;
  final String status; // Menunggu Konfirmasi | Diproses | Dikirim | Selesai | Dibatalkan

  Order(this.id, this.no, this.date, this.shop, this.product, this.total, this.status);

  factory Order.fromJson(Map<String, dynamic> j) {
    final d = DateTime.tryParse('${j['created_at']}')?.toLocal();
    return Order(
      j['id'] as int,
      '#TF-${j['id'].toString().padLeft(5, '0')}',
      d == null ? '' : '${d.day}/${d.month}/${d.year}',
      (j['seller'] is Map ? j['seller']['name'] : 'Penjual') as String,
      Product.fromJson(j['product'] as Map<String, dynamic>),
      (j['total'] as num).toInt(),
      _statusLabel(j['status'] as String),
    );
  }
}

class User {
  final int id, balance;
  final String name, email, role;
  final String? city;

  User.fromJson(Map<String, dynamic> j)
      : id = j['id'] as int,
        name = j['name'],
        email = j['email'],
        role = j['role'] ?? 'user',
        city = j['city'],
        balance = ((j['balance'] ?? 0) as num).toInt();
}

// ---------- State aplikasi ----------
class Store extends ChangeNotifier {
  static final Store i = Store._();
  Store._();

  User? user; // null = tamu (belum masuk)
  bool loading = false;
  String? error;

  final catalog = <Product>[];
  final categories = <Category>[];
  String? heroUrl; // foto banner Beranda dari server (null = foto bawaan)
  final cart = <Product>[];
  final wish = <int>{};
  final orders = <Order>[];

  List<String> get categoryNames => categories.map((c) => c.name).toList();
  int get subtotal => cart.fold(0, (a, p) => a + p.price);
  int get total => cart.isEmpty ? 0 : subtotal + 8000; // ongkir flat + layanan - promo

  // ----- Sesi & akun -----
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    Api.token = prefs.getString('token');
    if (Api.token != null) {
      try {
        user = User.fromJson(await Api.get('/me'));
      } on ApiException catch (e) {
        if (!e.offline) {
          Api.token = null;
          await prefs.remove('token');
        }
      }
    }
    notifyListeners();
    loadProducts(); // tamu pun bisa melihat produk
    loadMeta();
    if (user != null) loadOrders();
  }

  Future<void> login(String email, String password) async =>
      _auth(await Api.post('/login', {'email': email, 'password': password}));

  Future<void> register(String name, String email, String password, String city) async => _auth(
      await Api.post('/register', {'name': name, 'email': email, 'password': password, if (city.isNotEmpty) 'city': city}));

  Future<void> _auth(dynamic res) async {
    Api.token = res['token'];
    user = User.fromJson(res['user']);
    (await SharedPreferences.getInstance()).setString('token', Api.token!);
    notifyListeners();
    loadProducts();
    loadOrders();
  }

  Future<void> logout() async {
    try {
      await Api.post('/logout', {});
    } catch (_) {}
    Api.token = null;
    user = null;
    cart.clear();
    orders.clear();
    (await SharedPreferences.getInstance()).remove('token');
    tab.value = 0;
    notifyListeners();
  }

  // ----- Data dari API -----
  Future<void> loadProducts() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final all = <Product>[];
      var page = 1, last = 1;
      do {
        final r = await Api.get('/products?page=$page');
        all.addAll((r['data'] as List).map((j) => Product.fromJson(j as Map<String, dynamic>)));
        last = r['last_page'] as int;
        page++;
      } while (page <= last);
      catalog
        ..clear()
        ..addAll(all);
    } on ApiException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  /// Kategori dan foto banner (diatur admin).
  Future<void> loadMeta() async {
    try {
      final c = await Api.get('/categories') as List;
      categories
        ..clear()
        ..addAll(c.map((j) => Category.fromJson(j as Map<String, dynamic>)));
      final s = await Api.get('/settings');
      heroUrl = s['hero_image_url'] as String?;
    } on ApiException catch (_) {}
    notifyListeners();
  }

  Future<void> loadOrders() async {
    try {
      final r = await Api.get('/orders') as List;
      orders
        ..clear()
        ..addAll(r.map((j) => Order.fromJson(j as Map<String, dynamic>)));
    } on ApiException catch (_) {}
    notifyListeners();
  }

  Future<void> refreshUser() async {
    try {
      user = User.fromJson(await Api.get('/me'));
    } on ApiException catch (_) {}
    notifyListeners();
  }

  /// Segarkan semuanya (produk, kategori, banner, dan data akun kalau sudah masuk).
  Future<void> refreshAll() => Future.wait<void>([
    loadProducts(),
    loadMeta(),
    if (user != null) loadOrders(),
    if (user != null) refreshUser(),
  ]);

  // ----- Keranjang & wishlist (lokal di aplikasi) -----
  bool add(Product p) {
    if (cart.contains(p)) return false; // barang thrift hanya 1 (1 of 1)
    cart.add(p);
    notifyListeners();
    return true;
  }

  void remove(Product p) {
    cart.remove(p);
    notifyListeners();
  }

  void toggleWish(int id) {
    wish.contains(id) ? wish.remove(id) : wish.add(id);
    notifyListeners();
  }

  // ----- Transaksi lewat API -----
  /// Membuat satu pesanan per barang (dan mengunggah bukti bayar kalau ada).
  /// Barang yang gagal dipesan tetap ada di keranjang.
  Future<void> checkout(String method, {Upload? proof}) async {
    String? failed;
    for (final p in List<Product>.of(cart)) {
      try {
        final order = await Api.post('/orders', {'product_id': p.id, 'method': method});
        cart.remove(p);
        if (proof != null) {
          try {
            await Api.upload('/orders/${order['id']}/proof', {}, [Upload('proof', proof.name, proof.bytes)]);
          } on ApiException catch (_) {} // bukti bisa diunggah ulang nanti
        }
      } on ApiException catch (e) {
        if (e.offline) rethrow;
        failed = '${p.name}: ${e.message}';
      }
    }
    await Future.wait([loadOrders(), loadProducts()]);
    if (failed != null) throw ApiException(failed);
  }

  Future<void> received(Order o) async {
    await Api.patch('/orders/${o.id}/received');
    await loadOrders();
  }

  /// Jual barang (dengan foto): masuk status "menunggu kurasi" sampai disetujui admin.
  Future<void> sell(Map<String, String> fields, List<Upload> photos) async {
    await Api.upload('/products', fields, photos);
  }
}

// Pindah tab dari layar mana pun, dan filter kategori dari Beranda.
final tab = ValueNotifier<int>(0);
final catFilter = ValueNotifier<String?>(null);
