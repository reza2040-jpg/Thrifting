import 'package:flutter/material.dart';
import 'api.dart';
import 'data.dart';
import 'pick.dart';
import 'screens.dart';

const small = TextStyle(color: kMuted, fontSize: 12);

String orderLabel(String s) => switch (s) {
  'menunggu_konfirmasi' => 'Menunggu Konfirmasi',
  'diproses' => 'Diproses',
  'dikirim' => 'Dikirim',
  'selesai' => 'Selesai',
  'dibatalkan' => 'Dibatalkan',
  _ => s,
};

String productLabel(String s) => switch (s) {
  'pending' => 'Menunggu Kurasi',
  'published' => 'Tayang',
  'reserved' => 'Dipesan',
  'sold' => 'Terjual',
  _ => s,
};

int num0(dynamic v) => (v as num?)?.toInt() ?? 0;

Widget box(List<Widget> children) => Container(
  margin: const EdgeInsets.only(bottom: 12),
  padding: const EdgeInsets.all(14),
  decoration: BoxDecoration(border: Border.all(color: kLine), borderRadius: BorderRadius.circular(14)),
  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
);

/// Menjalankan aksi ke server, menampilkan hasilnya, lalu menyegarkan daftar dan data aplikasi.
Future<void> act(BuildContext c, Future<dynamic> Function() run, String ok, Future<void> Function() reload) async {
  final messenger = ScaffoldMessenger.of(c);
  try {
    await run();
    messenger.showSnackBar(SnackBar(content: Text(ok)));
    await reload();
    Store.i.refreshAll();
  } on ApiException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  }
}

// ===================== Daftar dari API (dipakai semua tab Toko) =====================
typedef ItemBuilder = Widget Function(BuildContext context, Map<String, dynamic> item, Future<void> Function() reload);

class ApiList extends StatefulWidget {
  const ApiList(this.path, this.empty, this.item, {super.key});
  final String path, empty;
  final ItemBuilder item;
  @override
  State<ApiList> createState() => _ApiListState();
}

class _ApiListState extends State<ApiList> {
  List<dynamic>? items;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final r = await Api.get(widget.path);
      final list = (r is Map ? r['data'] : r) as List;
      if (mounted) {
        setState(() {
          items = list;
          error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(error!, textAlign: TextAlign.center),
            const SizedBox(height: 10),
            FilledButton(onPressed: load, child: const Text('Coba lagi')),
          ]),
        ),
      );
    }
    if (items == null) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: items!.isEmpty
            ? [Padding(padding: const EdgeInsets.all(32), child: Center(child: Text(widget.empty)))]
            : [for (final it in items!) widget.item(context, it as Map<String, dynamic>, load)],
      ),
    );
  }
}

// ===================== Tab Toko =====================
class TokoScreen extends StatelessWidget {
  const TokoScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Store.i,
    builder: (_, __) {
      if (Store.i.user == null) {
        return const SafeArea(child: LoginPrompt('Masuk untuk mulai berjualan dan mengelola tokomu.'));
      }
      final admin = Store.i.user?.role == 'admin';
      final tabs = ['Produk Saya', 'Pesanan Masuk', if (admin) 'Kurasi', if (admin) 'Pembayaran', if (admin) 'Tampilan'];
      return DefaultTabController(
        key: ValueKey(admin),
        length: tabs.length,
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(admin ? 'Toko & Admin' : 'Toko Saya', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                FilledButton.tonal(onPressed: () => openJual(context), child: const Text('+ Jual Barang')),
              ]),
            ),
            TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [for (final t in tabs) Tab(text: t)]),
            Expanded(
              child: TabBarView(children: [
                const _MyProducts(),
                const _Sales(),
                if (admin) const _Curation(),
                if (admin) const _Payments(),
                if (admin) const _Appearance(),
              ]),
            ),
          ]),
        ),
      );
    },
  );
}

// Penjual: produk milik sendiri
class _MyProducts extends StatelessWidget {
  const _MyProducts();
  @override
  Widget build(BuildContext context) => ApiList(
    '/my/products',
    'Kamu belum menjual barang apa pun.',
        (c, p, reload) => box([
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Text(p['name'] as String, style: bold)),
        const SizedBox(width: 8),
        Pill(productLabel(p['status'] as String)),
      ]),
      Text('${p['brand']} • Ukuran ${p['size']}', style: small),
      Text(rp(num0(p['price'])), style: const TextStyle(color: kGreen, fontWeight: FontWeight.bold)),
    ]),
  );
}

// Penjual: pesanan masuk
class _Sales extends StatelessWidget {
  const _Sales();
  @override
  Widget build(BuildContext context) => ApiList('/sales', 'Belum ada pesanan masuk.', (c, o, reload) {
    final status = o['status'] as String;
    return box([
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text('#TF-${o['id'].toString().padLeft(5, '0')} • ${o['buyer']?['name'] ?? ''}', style: small),
        Pill(orderLabel(status)),
      ]),
      const SizedBox(height: 6),
      Text(o['product']['name'] as String, style: bold),
      Text(rp(num0(o['total'])), style: const TextStyle(color: kGreen, fontWeight: FontWeight.bold)),
      if (status == 'menunggu_konfirmasi') const Text('Menunggu admin mengonfirmasi pembayaran.', style: small),
      if (status == 'diproses')
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            onPressed: () => act(c, () => Api.patch('/orders/${o['id']}/ship'), 'Pesanan ditandai dikirim', reload),
            child: const Text('Kirim Barang'),
          ),
        ),
    ]);
  });
}

// Admin: produk yang menunggu kurasi
class _Curation extends StatelessWidget {
  const _Curation();
  @override
  Widget build(BuildContext context) => ApiList(
    '/admin/products',
    'Tidak ada produk yang menunggu kurasi.',
        (c, p, reload) {
      final photos = ((p['image_urls'] as List?) ?? const []).map((e) => e.toString()).toList();
      return box([
        Text(p['name'] as String, style: bold),
        Text('${p['brand']} • ${p['category']} • Ukuran ${p['size']} • Kondisi ${p['cond']}', style: small),
        Text('Penjual: ${p['seller']?['name'] ?? '-'} • ${rp(num0(p['price']))}', style: small),
        if (photos.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: SizedBox(
              height: 90,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final u in photos)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(u, height: 90, width: 90, fit: BoxFit.cover, cacheWidth: 300)),
                  ),
              ]),
            ),
          ),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            onPressed: () => act(c, () => Api.patch('/admin/products/${p['id']}/publish'), 'Produk diterbitkan', reload),
            child: const Text('Terbitkan'),
          ),
        ),
      ]);
    },
  );
}

// Admin: pembayaran yang perlu dicek (lengkap dengan bukti bayar)
class _Payments extends StatelessWidget {
  const _Payments();
  @override
  Widget build(BuildContext context) => ApiList('/admin/payments', 'Tidak ada pembayaran yang menunggu.', (c, y, reload) {
    final o = y['order'] as Map<String, dynamic>;
    final proof = y['proof_url'] as String?;
    return box([
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text('Pesanan #TF-${o['id'].toString().padLeft(5, '0')}', style: small),
        Pill(y['method'] == 'qris' ? 'QRIS' : 'Transfer'),
      ]),
      const SizedBox(height: 6),
      Text(o['product']['name'] as String, style: bold),
      Text('Pembeli: ${o['buyer']?['name'] ?? '-'} • ${rp(num0(o['total']))}', style: small),
      const SizedBox(height: 8),
      if (proof != null)
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(proof, height: 180, width: double.infinity, fit: BoxFit.cover, cacheWidth: 800),
        )
      else
        const Text('Belum ada bukti bayar.', style: small),
      const SizedBox(height: 8),
      Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        OutlinedButton(
          onPressed: () => act(c, () => Api.patch('/admin/payments/${y['id']}/reject'), 'Pembayaran ditolak', reload),
          child: const Text('Tolak'),
        ),
        const SizedBox(width: 8),
        FilledButton(
          onPressed: () => act(c, () => Api.patch('/admin/payments/${y['id']}/confirm'), 'Pembayaran dikonfirmasi', reload),
          child: const Text('Konfirmasi'),
        ),
      ]),
    ]);
  });
}

// Admin: kelola foto banner Beranda dan kategori (tambah, ubah nama/foto, hapus)
class _Appearance extends StatelessWidget {
  const _Appearance();

  /// Menjalankan aksi, lalu memuat ulang kategori, banner, dan produk.
  Future<void> _run(BuildContext c, Future<dynamic> Function() job, String ok) async {
    final messenger = ScaffoldMessenger.of(c);
    try {
      await job();
      await Future.wait([Store.i.loadMeta(), Store.i.loadProducts()]);
      messenger.showSnackBar(SnackBar(content: Text(ok)));
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _changeHero(BuildContext c) async {
    final r = await pickPhotos(multiple: false, field: 'image');
    if (r.isEmpty || !c.mounted) return;
    await _run(c, () => Api.upload('/admin/settings/hero', {}, r), 'Foto banner diganti');
  }

  Future<void> _categoryDialog(BuildContext c, {Category? cat}) async {
    final name = TextEditingController(text: cat?.name ?? '');
    Upload? photo;
    final ok = await showDialog<bool>(
      context: c,
      builder: (dc) => StatefulBuilder(
        builder: (dc, setS) => AlertDialog(
          title: Text(cat == null ? 'Tambah kategori' : 'Edit kategori'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Nama kategori')),
              const SizedBox(height: 14),
              if (photo != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.memory(photo!.bytes, height: 110, width: 110, fit: BoxFit.cover, cacheWidth: 330),
                )
              else if (cat != null)
                CategoryTile(cat, size: 110),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final r = await pickPhotos(multiple: false, field: 'image');
                  if (r.isNotEmpty) setS(() => photo = r.first);
                },
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: Text(photo == null ? 'Pilih foto kategori' : 'Ganti foto'),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dc, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(dc, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    if (ok != true || name.text.trim().isEmpty || !c.mounted) return;
    final files = [if (photo != null) photo!];
    if (cat == null) {
      await _run(c, () => Api.upload('/admin/categories', {'name': name.text.trim()}, files), 'Kategori ditambahkan');
    } else {
      await _run(c, () => Api.upload('/admin/categories/${cat.id}', {'name': name.text.trim()}, files), 'Kategori diperbarui');
    }
  }

  Future<void> _delete(BuildContext c, Category cat) async {
    final ok = await showDialog<bool>(
      context: c,
      builder: (dc) => AlertDialog(
        title: const Text('Hapus kategori?'),
        content: Text('Kategori "${cat.name}" akan dihapus. Kategori yang masih dipakai produk tidak bisa dihapus.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(dc, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true || !c.mounted) return;
    await _run(c, () => Api.delete('/admin/categories/${cat.id}'), 'Kategori dihapus');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Store.i,
    builder: (_, __) {
      final s = Store.i;
      return ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Foto banner Beranda', style: bold),
        const SizedBox(height: 4),
        const Text('Foto besar di bagian atas Beranda. Pakai foto orang atau gaya berpakaian dengan resolusi tinggi dan posisi subjek di tengah.',
            style: small),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: AspectRatio(
            aspectRatio: 1.1,
            child: s.heroUrl == null
                ? Image.asset('assets/images/hero.jpg', fit: BoxFit.cover, cacheWidth: 800)
                : Image.network(s.heroUrl!, fit: BoxFit.cover, cacheWidth: 800, errorBuilder: (_, __, ___) => Container(color: kSoft)),
          ),
        ),
        const SizedBox(height: 8),
        Row(children: [
          FilledButton.tonal(onPressed: () => _changeHero(context), child: const Text('Ganti foto banner')),
          const SizedBox(width: 8),
          if (s.heroUrl != null)
            TextButton(
              onPressed: () => _run(context, () => Api.delete('/admin/settings/hero'), 'Banner dikembalikan ke foto bawaan'),
              child: const Text('Kembalikan bawaan'),
            ),
        ]),
        const SizedBox(height: 24),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Kategori', style: bold),
          FilledButton.tonal(onPressed: () => _categoryDialog(context), child: const Text('+ Tambah kategori')),
        ]),
        const SizedBox(height: 8),
        for (final c in s.categories)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(border: Border.all(color: kLine), borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              CategoryTile(c, size: 52),
              const SizedBox(width: 12),
              Expanded(child: Text(c.name, style: bold)),
              IconButton(tooltip: 'Edit', onPressed: () => _categoryDialog(context, cat: c), icon: const Icon(Icons.edit_outlined)),
              IconButton(tooltip: 'Hapus', onPressed: () => _delete(context, c), icon: const Icon(Icons.delete_outline)),
            ]),
          ),
        if (s.categories.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Center(child: Text('Belum ada kategori'))),
      ]);
    },
  );
}
