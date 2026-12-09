import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'api.dart';
import 'data.dart';
import 'login.dart';
import 'pick.dart';

const bold = TextStyle(fontWeight: FontWeight.bold);

void go(BuildContext c, Widget w) => Navigator.push(c, MaterialPageRoute(builder: (_) => w));
void snack(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

/// Login hanya diminta saat dibutuhkan (bayar, jual, lihat akun). Mengembalikan true kalau sudah masuk.
Future<bool> ensureLogin(BuildContext c) async {
  if (Store.i.user != null) return true;
  final ok = await Navigator.push<bool>(c, MaterialPageRoute(builder: (_) => const LoginScreen()));
  return ok == true && Store.i.user != null;
}

Future<void> openJual(BuildContext c) async {
  if (await ensureLogin(c) && c.mounted) go(c, const JualScreen());
}

// ===================== Widget kecil =====================
class Pill extends StatelessWidget {
  const Pill(this.t, {super.key, this.bg = kMint, this.fg = kGreen});
  final String t;
  final Color bg, fg;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
    child: Text(t, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg)),
  );
}

class ProductImage extends StatelessWidget {
  const ProductImage(this.p, {super.key, this.big = false});
  final Product p;
  final bool big; // true untuk foto besar di halaman Detail

  Widget get _letter => Container(
      color: kSoft,
      alignment: Alignment.center,
      child: Text(p.brand[0], style: const TextStyle(fontSize: 42, fontWeight: FontWeight.bold, color: kGreen)));

  @override
  Widget build(BuildContext context) {
    // Foto didekode sesuai ukuran tampil supaya hemat memori dan scroll lebih lancar.
    final w = big ? 1080 : 600;
    // 1) foto dari server, 2) foto bawaan aplikasi (9 produk awal), 3) huruf merek
    if (p.images.isNotEmpty) {
      return Image.network(p.images.first,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          cacheWidth: w,
          errorBuilder: (_, __, ___) => _letter);
    }
    return p.hasPhoto
        ? Image.asset(p.image, fit: BoxFit.cover, width: double.infinity, height: double.infinity, cacheWidth: w)
        : _letter;
  }
}

class ProductCard extends StatelessWidget {
  const ProductCard(this.p, {super.key});
  final Product p;
  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    return GestureDetector(
      onTap: () => go(context, DetailScreen(p)),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(border: Border.all(color: kLine), borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Stack(fit: StackFit.expand, children: [
              ProductImage(p),
              Positioned(left: 8, top: 8, child: Pill('${p.condLabel} (${p.cond})', bg: kGreen, fg: Colors.white)),
              Positioned(
                right: 4,
                top: 4,
                child: ListenableBuilder(
                  listenable: s,
                  builder: (_, __) => IconButton(
                    style: IconButton.styleFrom(backgroundColor: Colors.white),
                    iconSize: 18,
                    icon: Icon(s.wish.contains(p.id) ? Icons.favorite : Icons.favorite_border,
                        color: s.wish.contains(p.id) ? Colors.red : kGreen),
                    onPressed: () => s.toggleWish(p.id),
                  ),
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${p.brand} • ${p.city}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: kMuted)),
              Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(rp(p.price), style: const TextStyle(fontWeight: FontWeight.bold, color: kGreen, fontSize: 16)),
              Text(rp(p.oldPrice),
                  style: const TextStyle(fontSize: 11, color: kMuted, decoration: TextDecoration.lineThrough)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Foto kategori: dari server kalau admin sudah mengunggah, kalau belum memakai foto bawaan.
class CategoryTile extends StatelessWidget {
  const CategoryTile(this.c, {super.key, this.size = 76});
  final Category c;
  final double size;

  static const _fallback = {'Kaos': 2, 'Kemeja': 1, 'Jaket': 6, 'Celana': 3, 'Hoodie': 8, 'Lainnya': 7};

  Widget get _letter => Container(
      color: kSoft,
      alignment: Alignment.center,
      child: Text(c.name[0], style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: kGreen)));

  Widget get _image {
    if (c.image != null) {
      return Image.network(c.image!, fit: BoxFit.cover, cacheWidth: 300, errorBuilder: (_, __, ___) => _letter);
    }
    final i = _fallback[c.name];
    return i == null ? _letter : Image.asset('assets/images/produk-$i.jpg', fit: BoxFit.cover, cacheWidth: 300);
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * .28),
    child: SizedBox(width: size, height: size, child: _image),
  );
}

Widget sectionHeader(String t, {String? action, VoidCallback? onAction}) => Padding(
  padding: const EdgeInsets.fromLTRB(20, 28, 12, 12),
  child: Row(children: [
    Expanded(child: Text(t, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
    if (action != null) TextButton(onPressed: onAction, child: Text(action)),
  ]),
);

Widget productGrid(List<Product> list, {bool scroll = true}) => GridView.builder(
  shrinkWrap: !scroll,
  physics: scroll ? const AlwaysScrollableScrollPhysics() : const NeverScrollableScrollPhysics(),
  padding: scroll ? const EdgeInsets.all(16) : EdgeInsets.zero,
  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: .62),
  itemCount: list.length,
  itemBuilder: (_, i) => ProductCard(list[i]),
);

Widget line(String a, String b, {TextStyle? s}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(a, style: s), Text(b, style: s)]),
);

// Tampil saat produk belum termuat dari server (memuat / gagal terhubung).
Widget emptyState() => Center(
  child: ListenableBuilder(
    listenable: Store.i,
    builder: (_, __) => Store.i.loading
        ? const CircularProgressIndicator()
        : Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(Store.i.error ?? 'Belum ada produk', textAlign: TextAlign.center),
        const SizedBox(height: 10),
        FilledButton(onPressed: Store.i.refreshAll, child: const Text('Muat ulang')),
      ]),
    ),
  ),
);

/// Ajakan masuk untuk tamu (tab Profil dan Toko).
class LoginPrompt extends StatelessWidget {
  const LoginPrompt(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const CircleAvatar(radius: 32, backgroundColor: kMint, child: Icon(Icons.person_outline, size: 32, color: kGreen)),
        const SizedBox(height: 16),
        Text(text, textAlign: TextAlign.center, style: const TextStyle(color: kMuted)),
        const SizedBox(height: 16),
        FilledButton(onPressed: () => ensureLogin(context), child: const Text('Masuk / Daftar')),
      ]),
    ),
  );
}

// ===================== 1. Beranda =====================
class _Hero extends StatelessWidget {
  const _Hero({this.url});
  final String? url; // foto dari server (diatur admin); null = foto bawaan

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(26),
    child: AspectRatio(
      aspectRatio: 1.1,
      child: Stack(fit: StackFit.expand, children: [
        url == null
            ? Image.asset('assets/images/hero.jpg', fit: BoxFit.cover, cacheWidth: 1080)
            : Image.network(url!,
            fit: BoxFit.cover,
            alignment: const Alignment(0, -0.3),
            cacheWidth: 1080,
            errorBuilder: (_, __, ___) => Image.asset('assets/images/hero.jpg', fit: BoxFit.cover)),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Color(0xD91B2F25)],
              stops: [0.45, 1],
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 80,
          bottom: 20,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('KOLEKSI KURASI MUSIM INI',
                style: TextStyle(color: kMint, fontSize: 11, letterSpacing: 1.6, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            const Text('Fashion bekas,\ngaya tetap keren.',
                style: TextStyle(color: Colors.white, fontSize: 28, height: 1.15, fontWeight: FontWeight.w800)),
          ]),
        ),
        Positioned(
          right: 16,
          bottom: 20,
          child: Material(
            color: Colors.white,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => tab.value = 1,
              child: const Padding(padding: EdgeInsets.all(14), child: Icon(Icons.arrow_forward, color: kGreen)),
            ),
          ),
        ),
      ]),
    ),
  );
}

class BerandaScreen extends StatelessWidget {
  const BerandaScreen({super.key});
  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListenableBuilder(
      listenable: Store.i,
      builder: (_, __) {
        final s = Store.i;
        if (s.catalog.isEmpty) return emptyState();
        final fresh = s.catalog.take(6).toList();
        final more = s.catalog.skip(6).take(6).toList();
        return RefreshIndicator(
          onRefresh: s.refreshAll,
          child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 28), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
              child: Row(children: [
                const Text('THRIFTLY',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: kGreen)),
                const Spacer(),
                if (s.user == null) TextButton(onPressed: () => ensureLogin(context), child: const Text('Masuk')),
                IconButton(onPressed: () => tab.value = 1, icon: const Icon(Icons.search)),
                IconButton(
                  onPressed: () => tab.value = 2,
                  icon: Badge(
                    isLabelVisible: s.cart.isNotEmpty,
                    label: Text('${s.cart.length}'),
                    child: const Icon(Icons.shopping_bag_outlined),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 8),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _Hero(url: s.heroUrl)),
            const SizedBox(height: 14),
            const Center(
              child: Text('Terkurasi manual  ·  Bayar QRIS  ·  Retur 48 jam',
                  style: TextStyle(color: kMuted, fontSize: 12)),
            ),
            sectionHeader('Belanja per kategori'),
            SizedBox(
              height: 108,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                for (final c in s.categories)
                  GestureDetector(
                    onTap: () {
                      catFilter.value = c.name;
                      tab.value = 1;
                    },
                    child: Padding(
                      padding: const EdgeInsets.only(right: 14),
                      child: SizedBox(
                        width: 76,
                        child: Column(children: [
                          CategoryTile(c),
                          const SizedBox(height: 8),
                          Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
            sectionHeader('Baru masuk', action: 'Lihat semua', onAction: () {
              catFilter.value = null;
              tab.value = 1;
            }),
            SizedBox(
              height: 262,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                for (final p in fresh)
                  Padding(padding: const EdgeInsets.only(right: 12), child: SizedBox(width: 156, child: ProductCard(p))),
              ]),
            ),
            if (more.isNotEmpty) ...[
              sectionHeader('Pilihan lainnya'),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: productGrid(more, scroll: false)),
            ],
            Container(
              margin: const EdgeInsets.fromLTRB(16, 28, 16, 0),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: kMint, borderRadius: BorderRadius.circular(22)),
              child: Row(children: [
                const Icon(Icons.sell_outlined, color: kGreen, size: 34),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Lemari penuh?', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    Text('Jual pakaian yang tak terpakai di THRIFTLY.', style: TextStyle(color: kGreen, fontSize: 13)),
                  ]),
                ),
                TextButton(onPressed: () => openJual(context), child: const Text('Mulai jual')),
              ]),
            ),
          ]),
        );
      },
    ),
  );
}

// ===================== 2. Katalog =====================
class KatalogScreen extends StatefulWidget {
  const KatalogScreen({super.key});
  @override
  State<KatalogScreen> createState() => _KatalogState();
}

class _KatalogState extends State<KatalogScreen> {
  String q = '';
  int sort = 0;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListenableBuilder(
      listenable: Listenable.merge([Store.i, catFilter]),
      builder: (_, __) {
        if (Store.i.catalog.isEmpty) return emptyState();
        final cat = catFilter.value;
        final list = Store.i.catalog
            .where((p) => (cat == null || p.cat == cat) && (q.isEmpty || '${p.name} ${p.brand}'.toLowerCase().contains(q.toLowerCase())))
            .toList();
        if (sort == 1) list.sort((a, b) => a.price.compareTo(b.price));
        if (sort == 2) list.sort((a, b) => b.price.compareTo(a.price));
        return Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => q = v),
              decoration: InputDecoration(
                hintText: 'Cari jaket vintage, kaos band…',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: kSoft,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
              for (final c in <String?>[null, ...Store.i.categoryNames])
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(label: Text(c ?? 'Semua'), selected: cat == c, onSelected: (_) => catFilter.value = c),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('${list.length} produk preloved', style: const TextStyle(color: kMuted)),
              PopupMenuButton<int>(
                onSelected: (v) => setState(() => sort = v),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 0, child: Text('Terpopuler')),
                  PopupMenuItem(value: 1, child: Text('Harga terendah')),
                  PopupMenuItem(value: 2, child: Text('Harga tertinggi')),
                ],
                child: Row(children: [Text(['Terpopuler', 'Harga terendah', 'Harga tertinggi'][sort]), const Icon(Icons.arrow_drop_down)]),
              ),
            ]),
          ),
          Expanded(
            child: list.isEmpty
                ? const Center(child: Text('Tidak ada produk yang cocok'))
                : RefreshIndicator(onRefresh: Store.i.refreshAll, child: productGrid(list)),
          ),
        ]);
      },
    ),
  );
}

// ===================== 3. Detail Produk =====================
class DetailScreen extends StatelessWidget {
  const DetailScreen(this.p, {super.key});
  final Product p;

  void _add(BuildContext c, bool buy) {
    final ok = Store.i.add(p);
    if (buy) {
      Navigator.of(c).popUntil((r) => r.isFirst);
      tab.value = 2;
    } else {
      snack(c, ok ? 'Ditambahkan ke keranjang' : 'Barang unik ini sudah ada di keranjang');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Detail Produk')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      ClipRRect(borderRadius: BorderRadius.circular(14), child: AspectRatio(aspectRatio: 1, child: ProductImage(p, big: true))),
      const SizedBox(height: 14),
      Wrap(spacing: 6, children: [
        Pill('● Kondisi: ${p.condLabel} (${p.cond}/10)'),
        const Pill('Stok: hanya 1 item', bg: Color(0xFFFBDCDC), fg: Color(0xFFAA3333)),
      ]),
      const SizedBox(height: 10),
      Text(p.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      Row(children: [
        Text(rp(p.price), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: kGreen)),
        const SizedBox(width: 8),
        Text(rp(p.oldPrice), style: const TextStyle(color: kMuted, decoration: TextDecoration.lineThrough)),
        const SizedBox(width: 8),
        Pill('Hemat ${p.discount}%'),
      ]),
      const SizedBox(height: 16),
      const Text('Spesifikasi', style: bold),
      const Divider(),
      line('Merek', p.brand),
      line('Ukuran', p.size),
      line('Kondisi', '${p.condLabel} (${p.cond}/10)'),
      line('Kategori', p.cat),
      line('Lokasi', p.city),
      const SizedBox(height: 12),
      const Text('Tentang barang ini', style: bold),
      const SizedBox(height: 6),
      const Text('Potongan preloved yang sudah dikurasi THRIFTLY. Ukuran dan kondisi sesuai foto dan skor di atas.',
          style: TextStyle(color: kMuted)),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(border: Border.all(color: kLine), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          const CircleAvatar(backgroundColor: kMint, child: Icon(Icons.storefront_outlined, color: kGreen)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Dijual oleh', style: TextStyle(color: kMuted, fontSize: 12)),
              Text(p.seller.isEmpty ? 'Penjual THRIFTLY' : p.seller, style: bold),
              Text(p.city, style: const TextStyle(color: kMuted, fontSize: 12)),
            ]),
          ),
        ]),
      ),
    ]),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => _add(context, false), child: const Text('Tambah ke Keranjang'))),
          const SizedBox(width: 10),
          Expanded(child: FilledButton(onPressed: () => _add(context, true), child: const Text('Beli Langsung'))),
        ]),
      ),
    ),
  );
}

// ===================== 4. Keranjang =====================
class KeranjangScreen extends StatelessWidget {
  const KeranjangScreen({super.key});

  Future<void> _toPayment(BuildContext c) async {
    if (await ensureLogin(c) && c.mounted) go(c, const PembayaranScreen());
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListenableBuilder(
      listenable: Store.i,
      builder: (_, __) {
        final s = Store.i;
        if (s.cart.isEmpty) {
          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Keranjang masih kosong'),
              const SizedBox(height: 10),
              FilledButton(onPressed: () => tab.value = 1, child: const Text('Mulai belanja')),
            ]),
          );
        }
        return ListView(padding: const EdgeInsets.all(16), children: [
          Text('Keranjang Belanja (${s.cart.length})', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          for (final p in s.cart)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(border: Border.all(color: kLine), borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(width: 80, height: 80, child: ProductImage(p))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: bold),
                    Text('Ukuran ${p.size} • ${p.condLabel}', style: const TextStyle(color: kMuted, fontSize: 12)),
                    Text(rp(p.price), style: const TextStyle(color: kGreen, fontWeight: FontWeight.bold)),
                  ]),
                ),
                IconButton(onPressed: () => s.remove(p), icon: const Icon(Icons.delete_outline)),
              ]),
            ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(border: Border.all(color: kLine), borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              line('Subtotal Produk', rp(s.subtotal)),
              line('Ongkir (flat) + Layanan', 'Rp 23.000'),
              line('Diskon Promo (THRIFTHEMAT)', '- Rp 15.000'),
              const Divider(),
              line('Total Pembayaran', rp(s.total), s: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: kGreen)),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => _toPayment(context),
                  child: Text(s.user == null ? 'Masuk untuk membayar →' : 'Lanjut ke Pembayaran →'),
                ),
              ),
            ]),
          ),
        ]);
      },
    ),
  );
}

// ===================== 5. Pembayaran (manual: QRIS / transfer) =====================
class PembayaranScreen extends StatefulWidget {
  const PembayaranScreen({super.key});
  @override
  State<PembayaranScreen> createState() => _PembayaranState();
}

class _PembayaranState extends State<PembayaranScreen> {
  int m = 0; // 0 = QRIS, 1 = transfer bank
  bool busy = false;
  Upload? proof; // foto bukti bayar (opsional)
  late final int total = Store.i.total;

  Future<void> _pickProof() async {
    final r = await pickPhotos(multiple: false, field: 'proof');
    if (r.isNotEmpty && mounted) setState(() => proof = r.first);
  }

  Future<void> _pay() async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    setState(() => busy = true);
    try {
      await Store.i.checkout(m == 0 ? 'qris' : 'transfer', proof: proof);
      nav.popUntil((r) => r.isFirst);
      tab.value = 3;
      messenger.showSnackBar(const SnackBar(content: Text('Pesanan dibuat. Admin akan mengecek pembayaranmu.')));
    } on ApiException catch (e) {
      if (mounted) setState(() => busy = false);
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pembayaran')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      SegmentedButton<int>(
        segments: const [ButtonSegment(value: 0, label: Text('QRIS')), ButtonSegment(value: 1, label: Text('Transfer Bank'))],
        selected: {m},
        onSelectionChanged: (s) => setState(() => m = s.first),
      ),
      const SizedBox(height: 20),
      if (m == 0)
        Column(children: [
          QrImageView(data: 'THRIFTLY-DEMO-$total', size: 200),
          const Text('Contoh kode QR (demo, bukan QRIS asli)', style: TextStyle(color: kMuted, fontSize: 12)),
        ])
      else
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: kSoft, borderRadius: BorderRadius.circular(12)),
          child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Bank (contoh)', style: TextStyle(color: kMuted)),
            Text('0000 0000 0000', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            Text('a.n. THRIFTLY', style: TextStyle(color: kMuted)),
          ]),
        ),
      const SizedBox(height: 20),
      const Text('Total Pembayaran', style: bold),
      Text(rp(total), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: kGreen)),
      const SizedBox(height: 12),
      Text('1. ${m == 0 ? 'Scan kode dengan m-banking atau e-wallet' : 'Transfer ke rekening di atas'}\n2. Bayar sesuai total\n3. Unggah bukti bayar (opsional)\n4. Klik “Saya sudah bayar”',
          style: const TextStyle(color: kMuted, height: 1.6)),
      const SizedBox(height: 8),
      const Text('Pembayaran dikonfirmasi manual oleh admin THRIFTLY, lalu pesanan diteruskan ke penjual.',
          style: TextStyle(color: kMuted, fontSize: 12)),
      const SizedBox(height: 16),
      OutlinedButton.icon(
        onPressed: _pickProof,
        icon: const Icon(Icons.upload_file),
        label: Text(proof == null ? 'Unggah bukti bayar (opsional)' : 'Ganti bukti bayar'),
      ),
      if (proof != null)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.memory(proof!.bytes, height: 160, width: double.infinity, fit: BoxFit.cover, cacheWidth: 800),
          ),
        ),
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: busy ? null : _pay,
          child: busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Saya sudah bayar'),
        ),
      ),
    ]),
  );
}

// ===================== 6. Jual Barang =====================
class JualScreen extends StatefulWidget {
  const JualScreen({super.key});
  @override
  State<JualScreen> createState() => _JualState();
}

class _JualState extends State<JualScreen> {
  String n = '', b = '', city = 'Bandung', size = 'M';
  late String cat = Store.i.categoryNames.isEmpty ? '' : Store.i.categoryNames.first;
  int price = 0;
  double cond = 9.5;
  bool busy = false;
  List<Upload> photos = [];

  Product get preview => Product(0, n.isEmpty ? 'Nama produk' : n, b.isEmpty ? 'Preloved' : b, city,
      price, price * 3, size, cond, cat);

  Future<void> _pickPhotos() async {
    final r = await pickPhotos();
    if (!mounted) return;
    setState(() => photos = [...photos, ...r].take(5).toList());
  }

  Future<void> _submit() async {
    if (n.trim().isEmpty || b.trim().isEmpty || city.trim().isEmpty || price < 1000) {
      return snack(context, 'Lengkapi nama, merek, kota, dan harga (minimal Rp 1.000)');
    }
    if (cat.isEmpty) return snack(context, 'Pilih kategori dulu');
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    setState(() => busy = true);
    try {
      await Store.i.sell({
        'name': n.trim(),
        'brand': b.trim(),
        'city': city.trim(),
        'price': price.toString(),
        'size': size,
        'cond': cond == cond.roundToDouble() ? cond.toInt().toString() : cond.toString(),
        'category': cat,
      }, photos);
      nav.pop();
      messenger.showSnackBar(const SnackBar(content: Text('Produk dikirim. Menunggu kurasi admin sebelum tampil di katalog.')));
    } on ApiException catch (e) {
      if (mounted) setState(() => busy = false);
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final names = Store.i.categoryNames;
    return Scaffold(
      appBar: AppBar(title: const Text('Jual Pakaian Preloved')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Isi detail dengan akurat agar pakaianmu cepat laku.', style: TextStyle(color: kMuted)),
        const SizedBox(height: 12),
        TextFormField(decoration: const InputDecoration(labelText: 'Nama produk'), onChanged: (v) => setState(() => n = v)),
        TextFormField(decoration: const InputDecoration(labelText: 'Merek'), onChanged: (v) => setState(() => b = v)),
        TextFormField(initialValue: city, decoration: const InputDecoration(labelText: 'Kota asal'), onChanged: (v) => setState(() => city = v)),
        TextFormField(
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Harga jual (Rp)'),
          onChanged: (v) => setState(() => price = int.tryParse(v) ?? 0),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: names.contains(cat) ? cat : null,
          decoration: const InputDecoration(labelText: 'Kategori'),
          items: [for (final c in names) DropdownMenuItem(value: c, child: Text(c))],
          onChanged: (v) => setState(() => cat = v ?? ''),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<double>(
          value: cond,
          decoration: const InputDecoration(labelText: 'Kondisi'),
          items: const [
            DropdownMenuItem(value: 10, child: Text('Baru dengan Tag (BNWT)')),
            DropdownMenuItem(value: 9.5, child: Text('Seperti Baru')),
            DropdownMenuItem(value: 9, child: Text('Sangat Baik')),
            DropdownMenuItem(value: 8.5, child: Text('Layak Pakai')),
          ],
          onChanged: (v) => setState(() => cond = v!),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 6, children: [
          for (final s in ['XS', 'S', 'M', 'L', 'XL', 'XXL', 'All Size'])
            ChoiceChip(label: Text(s), selected: size == s, onSelected: (_) => setState(() => size = s)),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          const Text('Foto produk', style: bold),
          const Spacer(),
          TextButton.icon(
            onPressed: _pickPhotos,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: const Text('Tambah foto'),
          ),
        ]),
        if (photos.isEmpty)
          const Text('Belum ada foto (maks. 5). Foto pertama jadi foto utama.', style: TextStyle(color: kMuted, fontSize: 12)),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var i = 0; i < photos.length; i++)
            Stack(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.memory(photos[i].bytes, width: 80, height: 80, fit: BoxFit.cover, cacheWidth: 240),
              ),
              Positioned(
                right: 2,
                top: 2,
                child: GestureDetector(
                  onTap: () => setState(() => photos.removeAt(i)),
                  child: const CircleAvatar(radius: 10, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 12, color: Colors.white)),
                ),
              ),
            ]),
        ]),
        const SizedBox(height: 16),
        const Text('Pratinjau katalog', style: bold),
        const SizedBox(height: 8),
        Center(child: SizedBox(width: 180, height: 300, child: ProductCard(preview))),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: busy ? null : _submit,
            child: busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Kirim untuk Dikurasi →'),
          ),
        ),
      ]),
    );
  }
}

// ===================== 7. Profil & Pesanan =====================
class ProfilScreen extends StatefulWidget {
  const ProfilScreen({super.key});
  @override
  State<ProfilScreen> createState() => _ProfilState();
}

class _ProfilState extends State<ProfilScreen> {
  String f = 'Semua';
  static const tabs = ['Semua', 'Menunggu Konfirmasi', 'Diproses', 'Dikirim', 'Selesai', 'Dibatalkan'];

  Future<void> _received(Order o) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await Store.i.received(o);
      messenger.showSnackBar(const SnackBar(content: Text('Terima kasih! Pesanan selesai.')));
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListenableBuilder(
      listenable: Store.i,
      builder: (_, __) {
        final u = Store.i.user;
        if (u == null) return const LoginPrompt('Masuk untuk melihat pesanan dan mengelola akunmu.');
        final list = Store.i.orders.where((o) => f == 'Semua' || o.status == f).toList();
        return RefreshIndicator(
          onRefresh: Store.i.refreshAll,
          child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
            const Text('Akun & Pesanan', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(radius: 26, backgroundColor: kGreen, child: Icon(Icons.person, color: Colors.white)),
              title: Text('${u.name}${u.role == 'admin' ? ' (Admin)' : ''}', style: bold),
              subtitle: Text(u.email),
              trailing: TextButton(onPressed: Store.i.logout, child: const Text('Keluar')),
            ),
            const SizedBox(height: 12),
            const Text('Pesanan Saya', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            SizedBox(
              height: 48,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final t in tabs)
                  Padding(
                    padding: const EdgeInsets.only(right: 6, top: 6),
                    child: ChoiceChip(label: Text(t), selected: f == t, onSelected: (_) => setState(() => f = t)),
                  ),
              ]),
            ),
            if (list.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Belum ada pesanan'))),
            for (final o in list)
              Container(
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(border: Border.all(color: kLine), borderRadius: BorderRadius.circular(14)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text('${o.no} • ${o.date}', style: const TextStyle(fontSize: 11, color: kMuted)),
                    Pill(o.status),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(width: 64, height: 64, child: ProductImage(o.product))),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(o.product.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: bold),
                        Text(o.shop, style: const TextStyle(color: kMuted, fontSize: 12)),
                        Text(rp(o.total), style: const TextStyle(color: kGreen, fontWeight: FontWeight.bold)),
                      ]),
                    ),
                  ]),
                  if (o.status == 'Menunggu Konfirmasi')
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text('Admin sedang mengecek pembayaranmu.', style: TextStyle(color: kMuted, fontSize: 12)),
                    ),
                  Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                    TextButton(onPressed: () => go(context, DetailScreen(o.product)), child: const Text('Lihat Detail')),
                    if (o.status == 'Dikirim') FilledButton(onPressed: () => _received(o), child: const Text('Pesanan Diterima')),
                  ]),
                ]),
              ),
          ]),
        );
      },
    ),
  );
}
