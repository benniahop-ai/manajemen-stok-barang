import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const MaduraStockApp());
}

// ============================================================
// MODEL DATA  (sesuai Tabel 3.3: users, kategori, barang,
// barang_masuk, barang_keluar, backup_log)
// ============================================================

class Akun {
  final String nama;
  final String username;
  final String password; // Simulasi. Pada basis data asli: password_hash.
  final String role; // 'Admin' atau 'Petugas'

  const Akun({
    required this.nama,
    required this.username,
    required this.password,
    required this.role,
  });

  bool get admin => role == 'Admin';
}

class Barang {
  String kode;
  String nama;
  String kategori;
  String satuan;
  int stok;

  Barang({
    required this.kode,
    required this.nama,
    required this.kategori,
    required this.satuan,
    required this.stok,
  });

  Map<String, dynamic> toJson() => {
        'kode': kode,
        'nama': nama,
        'kategori': kategori,
        'satuan': satuan,
        'stok': stok,
      };

  factory Barang.fromJson(Map<String, dynamic> j) => Barang(
        kode: j['kode'] as String,
        nama: j['nama'] as String,
        kategori: j['kategori'] as String,
        satuan: j['satuan'] as String,
        stok: j['stok'] as int,
      );
}

class Aktivitas {
  String nama;
  String jenis; // 'Masuk' atau 'Keluar'
  int jumlah;
  DateTime tanggal;
  String keterangan;
  String petugas; // id_user pada tabel barang_masuk/barang_keluar

  Aktivitas({
    required this.nama,
    required this.jenis,
    required this.jumlah,
    required this.tanggal,
    this.keterangan = '',
    this.petugas = '-',
  });

  Map<String, dynamic> toJson() => {
        'nama': nama,
        'jenis': jenis,
        'jumlah': jumlah,
        'tanggal': tanggal.toIso8601String(),
        'keterangan': keterangan,
        'petugas': petugas,
      };

  factory Aktivitas.fromJson(Map<String, dynamic> j) => Aktivitas(
        nama: j['nama'] as String,
        jenis: j['jenis'] as String,
        jumlah: j['jumlah'] as int,
        tanggal: DateTime.parse(j['tanggal'] as String),
        keterangan: (j['keterangan'] ?? '') as String,
        petugas: (j['petugas'] ?? '-') as String,
      );
}

class LogBackup {
  final DateTime waktu;
  final String aksi; // Backup / Restore
  final String status; // Berhasil / Gagal
  final String lokasi;

  LogBackup({
    required this.waktu,
    required this.aksi,
    required this.status,
    required this.lokasi,
  });
}

/// Penyimpanan data sementara (di memori). Dipisah dari tampilan agar data
/// tidak hilang ketika pengguna logout. Pada versi web sebenarnya data ini
/// berada di basis data (MySQL/PostgreSQL/Firebase).
class DataToko {
  final List<Akun> akun = const [
    Akun(
        nama: 'Pemilik Toko',
        username: 'admin',
        password: 'admin123',
        role: 'Admin'),
    Akun(
        nama: 'Petugas Gudang',
        username: 'petugas',
        password: 'petugas123',
        role: 'Petugas'),
  ];

  List<String> kategori = [
    'Sembako',
    'Minuman',
    'Makanan',
    'Kebutuhan Rumah',
  ];

  List<Barang> barang = [
    Barang(
        kode: 'BRG001',
        nama: 'Beras',
        kategori: 'Sembako',
        satuan: 'Kg',
        stok: 35),
    Barang(
        kode: 'BRG002',
        nama: 'Minyak Goreng',
        kategori: 'Sembako',
        satuan: 'Liter',
        stok: 8),
    Barang(
        kode: 'BRG003',
        nama: 'Gula Pasir',
        kategori: 'Sembako',
        satuan: 'Kg',
        stok: 20),
    Barang(
        kode: 'BRG004',
        nama: 'Air Mineral',
        kategori: 'Minuman',
        satuan: 'Dus',
        stok: 5),
    Barang(
        kode: 'BRG005',
        nama: 'Mi Instan',
        kategori: 'Makanan',
        satuan: 'Bungkus',
        stok: 48),
  ];

  List<Aktivitas> aktivitas = [];

  // Salinan cadangan terakhir (disimpan sebagai teks JSON).
  String? backupJson;
  DateTime? backupWaktu;

  List<LogBackup> logBackup = [];

  /// Seluruh data diubah menjadi teks JSON agar bisa disimpan di luar
  /// aplikasi (file, catatan, WhatsApp, Google Drive, dll).
  String ekspor() {
    return const JsonEncoder.withIndent('  ').convert({
      'aplikasi': 'Manajemen Stok Toko Madura',
      'versi': 1,
      'dibuat': DateTime.now().toIso8601String(),
      'kategori': kategori,
      'barang': barang.map((b) => b.toJson()).toList(),
      'aktivitas': aktivitas.map((a) => a.toJson()).toList(),
    });
  }

  /// Memulihkan data dari teks JSON. Melempar exception bila format salah,
  /// dan data lama TIDAK diubah jika terjadi kesalahan.
  void impor(String teks) {
    final j = jsonDecode(teks) as Map<String, dynamic>;
    final kat = (j['kategori'] as List).map((e) => e as String).toList();
    final brg = (j['barang'] as List)
        .map((e) => Barang.fromJson(e as Map<String, dynamic>))
        .toList();
    final akt = (j['aktivitas'] as List)
        .map((e) => Aktivitas.fromJson(e as Map<String, dynamic>))
        .toList();
    kategori = kat;
    barang = brg;
    aktivitas = akt;
  }
}

final DataToko db = DataToko();

// ============================================================
// APLIKASI
// ============================================================

class MaduraStockApp extends StatefulWidget {
  const MaduraStockApp({super.key});

  @override
  State<MaduraStockApp> createState() => _MaduraStockAppState();
}

class _MaduraStockAppState extends State<MaduraStockApp> {
  Akun? pengguna;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Manajemen Stok Toko Madura',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF245C49),
        ),
        scaffoldBackgroundColor: const Color(0xFFF3F6F4),
        fontFamily: 'Arial',
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE8EEEA)),
          ),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          elevation: 0,
          centerTitle: false,
        ),
      ),
      home: pengguna == null
          ? HalamanLogin(onLogin: (a) => setState(() => pengguna = a))
          : HalamanUtama(
              pengguna: pengguna!,
              onLogout: () => setState(() => pengguna = null),
            ),
    );
  }
}

// ============================================================
// HALAMAN LOGIN  (Gambar 3.2 flowchart: login -> validasi)
// ============================================================

class HalamanLogin extends StatefulWidget {
  final void Function(Akun) onLogin;
  const HalamanLogin({super.key, required this.onLogin});

  @override
  State<HalamanLogin> createState() => _HalamanLoginState();
}

class _HalamanLoginState extends State<HalamanLogin> {
  final _user = TextEditingController();
  final _pass = TextEditingController();
  bool _sembunyi = true;
  String? _error;

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  void _masuk() {
    final u = _user.text.trim();
    final p = _pass.text;

    if (u.isEmpty || p.isEmpty) {
      setState(() => _error = 'Username dan password wajib diisi.');
      return;
    }

    for (final a in db.akun) {
      if (a.username == u && a.password == p) {
        widget.onLogin(a);
        return;
      }
    }
    // Skenario pengujian no. 2: kredensial tidak valid -> pesan kesalahan.
    setState(() => _error = 'Username atau password salah.');
  }

  @override
  Widget build(BuildContext context) {
    const hijau = Color(0xFF245C49);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF174B3B), Color(0xFF23664F)],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Center(
                        child: Icon(Icons.storefront_rounded,
                            size: 52, color: hijau),
                      ),
                      const SizedBox(height: 12),
                      const Center(
                        child: Text(
                          'TOKO MADURA',
                          style: TextStyle(
                              fontSize: 22, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const Center(
                        child: Text(
                          'Masuk untuk mengelola stok barang',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: _user,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Username',
                          prefixIcon: Icon(Icons.person_outline),
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _pass,
                        obscureText: _sembunyi,
                        onSubmitted: (_) => _masuk(),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: Icon(_sembunyi
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined),
                            onPressed: () =>
                                setState(() => _sembunyi = !_sembunyi),
                          ),
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Icon(Icons.error_outline,
                                color: Colors.red, size: 18),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(_error!,
                                  style: const TextStyle(color: Colors.red)),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: FilledButton(
                          onPressed: _masuk,
                          child: const Text('Masuk'),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F2ED),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Akun uji coba\n'
                          'Admin: admin / admin123\n'
                          'Petugas: petugas / petugas123',
                          style: TextStyle(fontSize: 12, height: 1.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// HALAMAN UTAMA
// ============================================================

class _ItemMenu {
  final String judul;
  final IconData ikon;
  final bool khususAdmin;
  const _ItemMenu(this.judul, this.ikon, {this.khususAdmin = false});
}

class HalamanUtama extends StatefulWidget {
  final Akun pengguna;
  final VoidCallback onLogout;

  const HalamanUtama({
    super.key,
    required this.pengguna,
    required this.onLogout,
  });

  @override
  State<HalamanUtama> createState() => _HalamanUtamaState();
}

class _HalamanUtamaState extends State<HalamanUtama> {
  int halaman = 0;

  final Color hijau = const Color(0xFF245C49);
  final Color hijauMuda = const Color(0xFFE8F2ED);

  final TextEditingController cariController = TextEditingController();

  // Pintasan ke data bersama.
  List<String> get kategori => db.kategori;
  List<Barang> get barang => db.barang;
  List<Aktivitas> get aktivitas => db.aktivitas;

  bool get admin => widget.pengguna.admin;

  // Layar sempit (HP) < 600 px. Jarak tepi dibuat lebih kecil di HP.
  bool get sempit => MediaQuery.of(context).size.width < 600;
  double get pad => sempit ? 16 : 24;

  static const List<_ItemMenu> _semuaMenu = [
    _ItemMenu('Dashboard', Icons.dashboard_outlined),
    _ItemMenu('Data Barang', Icons.inventory_2_outlined),
    _ItemMenu('Kategori', Icons.category_outlined),
    _ItemMenu('Barang Masuk', Icons.south_west),
    _ItemMenu('Barang Keluar', Icons.north_east),
    _ItemMenu('Laporan', Icons.assessment_outlined),
    // Pencadangan hanya untuk pengguna berwenang (Bab 3.6).
    _ItemMenu('Backup & Restore', Icons.backup_outlined, khususAdmin: true),
  ];

  List<_ItemMenu> get menu =>
      _semuaMenu.where((m) => !m.khususAdmin || admin).toList();

  @override
  void dispose() {
    cariController.dispose();
    super.dispose();
  }

  // ---------- Util ----------

  String formatTanggal(DateTime t) {
    String dua(int n) => n.toString().padLeft(2, '0');
    return '${dua(t.day)}/${dua(t.month)}/${t.year} ${dua(t.hour)}:${dua(t.minute)}';
  }

  void tampilkanPesan(String pesan) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(pesan),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Future<bool> konfirmasi(String judul, String isi, String tombol) async {
    final hasil = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(judul),
        content: Text(isi),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(tombol),
          ),
        ],
      ),
    );
    return hasil ?? false;
  }

  // Barang dengan stok 10 atau kurang dianggap hampir habis.
  List<Barang> get stokMenipis => barang.where((b) => b.stok <= 10).toList();

  // ---------- Notifikasi ----------

  void tampilkanNotifikasiStok() {
    showDialog(
      context: context,
      builder: (dialogContext) {
        final data = stokMenipis;
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.notifications_active, color: Colors.orange),
              SizedBox(width: 10),
              Expanded(child: Text('Peringatan Stok Barang')),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: data.isEmpty
                ? const Text('Semua stok barang masih dalam kondisi aman.')
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: data.map((b) {
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFFFF1DF),
                          child: Icon(Icons.warning_amber_rounded,
                              color: Colors.deepOrange),
                        ),
                        title: Text(b.nama,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('Sisa ${b.stok} ${b.satuan}'),
                        trailing: const Text(
                          'Menipis',
                          style: TextStyle(
                            color: Colors.deepOrange,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Mengerti'),
            ),
          ],
        );
      },
    );
  }

  Widget tombolNotifikasi() {
    final jumlah = stokMenipis.length;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: 'Notifikasi stok',
          onPressed: tampilkanNotifikasiStok,
          icon: const Icon(Icons.notifications_none_rounded, size: 26),
        ),
        if (jumlah > 0)
          Positioned(
            right: 5,
            top: 4,
            child: Container(
              padding: const EdgeInsets.all(4),
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              decoration: const BoxDecoration(
                color: Colors.redAccent,
                shape: BoxShape.circle,
              ),
              child: Text(
                jumlah > 9 ? '9+' : '$jumlah',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ---------- Barang ----------

  void tambahBarang({Barang? data}) {
    final kode = TextEditingController(text: data?.kode ?? '');
    final nama = TextEditingController(text: data?.nama ?? '');
    final stok = TextEditingController(text: data?.stok.toString() ?? '');
    final satuan = TextEditingController(text: data?.satuan ?? '');

    if (kategori.isEmpty) {
      tampilkanPesan('Tambahkan kategori terlebih dahulu');
      return;
    }

    String kategoriPilihan = (data != null && kategori.contains(data.kategori))
        ? data.kategori
        : kategori.first;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(data == null ? 'Tambah Barang' : 'Edit Barang'),
              content: SizedBox(
                width: 400,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: kode,
                        decoration: const InputDecoration(
                          labelText: 'Kode Barang',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: nama,
                        decoration: const InputDecoration(
                          labelText: 'Nama Barang',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: kategoriPilihan,
                        decoration: const InputDecoration(
                          labelText: 'Kategori',
                          border: OutlineInputBorder(),
                        ),
                        items: kategori
                            .map((k) =>
                                DropdownMenuItem(value: k, child: Text(k)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setDialogState(() => kategoriPilihan = v);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: satuan,
                        decoration: const InputDecoration(
                          labelText: 'Satuan',
                          hintText: 'Contoh: Kg, Liter, Dus',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: stok,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Stok',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: () {
                    final jumlah = int.tryParse(stok.text.trim());

                    if (kode.text.trim().isEmpty ||
                        nama.text.trim().isEmpty ||
                        satuan.text.trim().isEmpty ||
                        jumlah == null ||
                        jumlah < 0) {
                      tampilkanPesan('Lengkapi data dengan benar!');
                      return;
                    }

                    final kodeDuplikat = barang.any(
                      (b) =>
                          b.kode.toLowerCase() ==
                              kode.text.trim().toLowerCase() &&
                          b != data,
                    );

                    if (kodeDuplikat) {
                      tampilkanPesan('Kode barang sudah digunakan!');
                      return;
                    }

                    setState(() {
                      if (data == null) {
                        barang.add(
                          Barang(
                            kode: kode.text.trim(),
                            nama: nama.text.trim(),
                            kategori: kategoriPilihan,
                            satuan: satuan.text.trim(),
                            stok: jumlah,
                          ),
                        );
                      } else {
                        data.kode = kode.text.trim();
                        data.nama = nama.text.trim();
                        data.kategori = kategoriPilihan;
                        data.satuan = satuan.text.trim();
                        data.stok = jumlah;
                      }
                    });

                    Navigator.pop(context);
                    if (jumlah <= 10) {
                      tampilkanPesan(
                        'Data tersimpan. Peringatan: stok ${nama.text.trim()} hampir habis (tersisa $jumlah)!',
                      );
                    } else {
                      tampilkanPesan('Data barang berhasil disimpan');
                    }
                  },
                  child: const Text('Simpan'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> hapusBarang(Barang b) async {
    final ya = await konfirmasi(
      'Hapus barang?',
      '${b.nama} (${b.kode}) akan dihapus dari daftar barang. '
          'Riwayat transaksinya tetap tersimpan. '
          'Buat backup terlebih dahulu bila ragu.',
      'Hapus',
    );
    if (!ya) return;
    setState(() => barang.remove(b));
    tampilkanPesan('Barang dihapus');
  }

  // ---------- Kategori ----------

  void tambahKategori() {
    final controller = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Tambah Kategori'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(
              labelText: 'Nama Kategori',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                final nama = controller.text.trim();
                if (nama.isEmpty) return;

                if (kategori
                    .any((k) => k.toLowerCase() == nama.toLowerCase())) {
                  tampilkanPesan('Kategori sudah tersedia');
                  return;
                }

                setState(() => kategori.add(nama));
                Navigator.pop(context);
                tampilkanPesan('Kategori berhasil ditambahkan');
              },
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );
  }

  // ---------- Transaksi ----------

  void transaksi(String jenis) {
    if (barang.isEmpty) {
      tampilkanPesan('Tambahkan barang terlebih dahulu');
      return;
    }

    Barang pilihan = barang.first;
    final jumlahController = TextEditingController();
    final ketController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(jenis == 'Masuk' ? 'Barang Masuk' : 'Barang Keluar'),
              content: SizedBox(
                width: 400,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DropdownButtonFormField<Barang>(
                        value: pilihan,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Pilih Barang',
                          border: OutlineInputBorder(),
                        ),
                        items: barang
                            .map((b) =>
                                DropdownMenuItem(value: b, child: Text(b.nama)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setDialogState(() => pilihan = v);
                          }
                        },
                      ),
                      const SizedBox(height: 15),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Stok saat ini: ${pilihan.stok} ${pilihan.satuan}',
                        ),
                      ),
                      const SizedBox(height: 15),
                      TextField(
                        controller: jumlahController,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Jumlah Transaksi',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: ketController,
                        decoration: InputDecoration(
                          labelText: 'Keterangan (opsional)',
                          hintText: jenis == 'Masuk'
                              ? 'Contoh: kulakan dari agen'
                              : 'Contoh: terjual / rusak',
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: () {
                    final mentah = jumlahController.text.trim();
                    final jumlah = int.tryParse(mentah);

                    if (jumlah == null || jumlah <= 0) {
                      tampilkanPesan(
                        mentah.isEmpty
                            ? 'Jumlah belum diisi'
                            : 'Jumlah "$mentah" tidak valid. Isi angka bulat lebih dari 0',
                      );
                      return;
                    }

                    // Skenario pengujian no. 6: keluar melebihi stok ditolak.
                    if (jenis == 'Keluar' && jumlah > pilihan.stok) {
                      tampilkanPesan('Stok barang tidak mencukupi!');
                      return;
                    }

                    setState(() {
                      if (jenis == 'Masuk') {
                        pilihan.stok += jumlah;
                      } else {
                        pilihan.stok -= jumlah;
                      }

                      aktivitas.insert(
                        0,
                        Aktivitas(
                          nama: pilihan.nama,
                          jenis: jenis,
                          jumlah: jumlah,
                          tanggal: DateTime.now(),
                          keterangan: ketController.text.trim(),
                          petugas: widget.pengguna.nama,
                        ),
                      );
                    });

                    Navigator.pop(context);
                    if (pilihan.stok <= 10) {
                      tampilkanPesan(
                        'Transaksi berhasil. Peringatan: stok ${pilihan.nama} tersisa ${pilihan.stok} ${pilihan.satuan}!',
                      );
                    } else {
                      tampilkanPesan('Transaksi barang $jenis berhasil');
                    }
                  },
                  child: const Text('Simpan Transaksi'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ---------- Backup & Restore ----------

  /// Membuat salinan cadangan di memori + mencatat ke backup_log.
  void buatBackup() {
    setState(() {
      db.backupJson = db.ekspor();
      db.backupWaktu = DateTime.now();
      db.logBackup.insert(
        0,
        LogBackup(
          waktu: DateTime.now(),
          aksi: 'Backup',
          status: 'Berhasil',
          lokasi: 'Memori aplikasi',
        ),
      );
    });
    tampilkanPesan(
      'Backup dibuat. Untuk keamanan, salin juga ke luar aplikasi.',
    );
  }

  /// Menyalin seluruh data (JSON) ke clipboard supaya bisa ditempel dan
  /// disimpan di tempat terpisah (Catatan, WhatsApp "Pesan ke diri sendiri",
  /// Google Drive, file .json, dll).
  Future<void> salinBackup() async {
    final teks = db.ekspor();
    await Clipboard.setData(ClipboardData(text: teks));
    if (!mounted) return;
    setState(() {
      db.logBackup.insert(
        0,
        LogBackup(
          waktu: DateTime.now(),
          aksi: 'Backup',
          status: 'Berhasil',
          lokasi: 'Clipboard (disalin ke luar aplikasi)',
        ),
      );
    });
    tampilkanPesan('Data backup disalin. Tempel dan simpan di tempat aman.');
  }

  /// Menampilkan isi backup terakhir agar bisa diperiksa sebelum restore.
  void lihatBackup() {
    if (db.backupJson == null) {
      tampilkanPesan('Belum ada data backup');
      return;
    }
    final j = jsonDecode(db.backupJson!) as Map<String, dynamic>;
    final brg = (j['barang'] as List).cast<Map<String, dynamic>>();
    final kat = (j['kategori'] as List);
    final akt = (j['aktivitas'] as List);

    final selisihBarang = barang.length - brg.length;
    final selisihTransaksi = aktivitas.length - akt.length;

    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Isi Backup Terakhir'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Dibuat: ${formatTanggal(db.backupWaktu!)}'),
                const SizedBox(height: 8),
                Text('Isi backup: ${brg.length} barang, '
                    '${kat.length} kategori, ${akt.length} transaksi'),
                Text('Data sekarang: ${barang.length} barang, '
                    '${kategori.length} kategori, ${aktivitas.length} transaksi'),
                const SizedBox(height: 6),
                Text(
                  selisihBarang == 0 && selisihTransaksi == 0
                      ? 'Jumlah data sama dengan backup.'
                      : 'Ada perubahan sejak backup (barang ${selisihBarang >= 0 ? '+' : ''}$selisihBarang, '
                          'transaksi ${selisihTransaksi >= 0 ? '+' : ''}$selisihTransaksi).',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const Divider(height: 24),
                const Text('Daftar barang di backup:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                ...brg.map((b) => Text(
                    '• ${b['kode']} - ${b['nama']}: ${b['stok']} ${b['satuan']}')),
                const Divider(height: 24),
                const Text('Teks JSON lengkap:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F6F4),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SelectableText(
                    db.backupJson!,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  /// Memulihkan dari salinan di memori.
  Future<void> pulihkanBackup() async {
    if (db.backupJson == null) {
      tampilkanPesan('Belum ada data backup');
      return;
    }
    final ya = await konfirmasi(
      'Pulihkan data?',
      'Data saat ini akan diganti dengan backup '
          '${formatTanggal(db.backupWaktu!)}. Perubahan setelah waktu itu '
          'akan hilang.',
      'Pulihkan',
    );
    if (!ya) return;

    try {
      db.impor(db.backupJson!);
      setState(() {
        db.logBackup.insert(
          0,
          LogBackup(
            waktu: DateTime.now(),
            aksi: 'Restore',
            status: 'Berhasil',
            lokasi: 'Memori aplikasi',
          ),
        );
      });
      tampilkanPesan('Data berhasil dipulihkan dari backup');
    } catch (_) {
      setState(() {
        db.logBackup.insert(
          0,
          LogBackup(
            waktu: DateTime.now(),
            aksi: 'Restore',
            status: 'Gagal',
            lokasi: 'Memori aplikasi',
          ),
        );
      });
      tampilkanPesan('Restore gagal. Data lama tidak diubah.');
    }
  }

  /// Memulihkan dari teks JSON yang ditempel pengguna.
  void pulihkanDariTeks() {
    final c = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Pulihkan dari teks backup'),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tempel teks backup yang sebelumnya Anda salin. '
                  'Data saat ini akan diganti.',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: c,
                  maxLines: 10,
                  decoration: const InputDecoration(
                    hintText: '{ "aplikasi": "Manajemen Stok Toko Madura", ... }',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                try {
                  db.impor(c.text.trim());
                  setState(() {
                    db.logBackup.insert(
                      0,
                      LogBackup(
                        waktu: DateTime.now(),
                        aksi: 'Restore',
                        status: 'Berhasil',
                        lokasi: 'Teks backup (ditempel)',
                      ),
                    );
                  });
                  Navigator.pop(dialogContext);
                  tampilkanPesan('Data berhasil dipulihkan dari teks backup');
                } catch (_) {
                  setState(() {
                    db.logBackup.insert(
                      0,
                      LogBackup(
                        waktu: DateTime.now(),
                        aksi: 'Restore',
                        status: 'Gagal',
                        lokasi: 'Teks backup (ditempel)',
                      ),
                    );
                  });
                  tampilkanPesan(
                    'Format backup tidak valid. Data lama tidak diubah.',
                  );
                }
              },
              child: const Text('Pulihkan'),
            ),
          ],
        );
      },
    );
  }

  // ---------- Komponen tampilan ----------

  Widget kartuStatistik(
    String judul,
    String nilai,
    IconData icon,
    Color warna,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: warna.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: warna, size: 28),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    judul,
                    style: const TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    nilai,
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget dashboard() {
    final totalStok = barang.fold<int>(0, (jumlah, b) => jumlah + b.stok);
    final jumlahStokMenipis = stokMenipis.length;

    return SingleChildScrollView(
      padding: EdgeInsets.all(pad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Selamat datang, ${widget.pengguna.nama}!',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Pantau persediaan barang toko dengan lebih mudah.',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 25),
          LayoutBuilder(
            builder: (context, constraints) {
              int kolom = constraints.maxWidth > 800
                  ? 4
                  : constraints.maxWidth > 450
                      ? 2
                      : 1;

              return GridView.count(
                crossAxisCount: kolom,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: kolom == 1
                    ? 3.6
                    : constraints.maxWidth > 800
                        ? 2.2
                        : 2.4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  kartuStatistik('Jenis Barang', '${barang.length}',
                      Icons.inventory_2_outlined, hijau),
                  kartuStatistik('Total Stok', '$totalStok',
                      Icons.warehouse_outlined, Colors.blue),
                  kartuStatistik('Stok Menipis', '$jumlahStokMenipis',
                      Icons.warning_amber_rounded, Colors.orange),
                  kartuStatistik('Transaksi', '${aktivitas.length}',
                      Icons.receipt_long_outlined, Colors.purple),
                ],
              );
            },
          ),
          const SizedBox(height: 25),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Barang Terbaru',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                  const SizedBox(height: 15),
                  ...barang.take(5).map((b) {
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: hijauMuda,
                        child: Icon(Icons.inventory_2, color: hijau),
                      ),
                      title: Text(b.nama),
                      subtitle: Text(b.kode),
                      trailing: Text(
                        '${b.stok} ${b.satuan}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Peringatan Stok',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  ...stokMenipis.map((b) {
                    return ListTile(
                      leading: const Icon(Icons.warning_amber_rounded,
                          color: Colors.orange),
                      title: Text(b.nama),
                      subtitle: Text('Sisa stok: ${b.stok} ${b.satuan}'),
                    );
                  }),
                  if (jumlahStokMenipis == 0)
                    const Text('Tidak ada stok yang menipis.'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget halamanBarang() {
    final q = cariController.text.toLowerCase();
    final hasil = barang.where((b) {
      return b.nama.toLowerCase().contains(q) ||
          b.kode.toLowerCase().contains(q);
    }).toList();

    return Padding(
      padding: EdgeInsets.all(pad),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: cariController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Cari nama atau kode barang...',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              sempit
                  ? IconButton.filled(
                      tooltip: 'Tambah barang',
                      onPressed: () => tambahBarang(),
                      icon: const Icon(Icons.add),
                    )
                  : FilledButton.icon(
                      onPressed: () => tambahBarang(),
                      icon: const Icon(Icons.add),
                      label: const Text('Tambah'),
                    ),
            ],
          ),
          const SizedBox(height: 20),
          Expanded(
            child: hasil.isEmpty
                ? const Center(child: Text('Barang tidak ditemukan'))
                : ListView.builder(
                    itemCount: hasil.length,
                    itemBuilder: (context, i) {
                      final b = hasil[i];

                      return Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(12),
                          leading: CircleAvatar(
                            backgroundColor: hijauMuda,
                            child: Icon(Icons.inventory_2_outlined,
                                color: hijau),
                          ),
                          title: Text(
                            b.nama,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            '${b.kode} • ${b.kategori} • ${b.satuan}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${b.stok}',
                                style: TextStyle(
                                  color: b.stok <= 10 ? Colors.red : hijau,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 17,
                                ),
                              ),
                              PopupMenuButton<String>(
                                tooltip: 'Aksi',
                                onSelected: (v) {
                                  if (v == 'edit') tambahBarang(data: b);
                                  if (v == 'hapus') hapusBarang(b);
                                },
                                itemBuilder: (_) => [
                                  const PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Edit'),
                                  ),
                                  // Hapus hanya untuk Admin (hak akses).
                                  if (admin)
                                    const PopupMenuItem(
                                      value: 'hapus',
                                      child: Text('Hapus'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget halamanKategori() {
    return Padding(
      padding: EdgeInsets.all(pad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: tambahKategori,
              icon: const Icon(Icons.add),
              label: const Text('Tambah Kategori'),
            ),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: ListView(
              children: kategori.map((k) {
                final jumlah = barang.where((b) => b.kategori == k).length;

                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: hijauMuda,
                      child: Icon(Icons.category_outlined, color: hijau),
                    ),
                    title: Text(k),
                    subtitle: Text('$jumlah jenis barang'),
                    trailing: admin
                        ? IconButton(
                            icon: const Icon(Icons.delete_outline,
                                color: Colors.red),
                            onPressed: () {
                              if (barang.any((b) => b.kategori == k)) {
                                tampilkanPesan(
                                  'Kategori masih digunakan oleh barang',
                                );
                                return;
                              }
                              setState(() => kategori.remove(k));
                            },
                          )
                        : null,
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget halamanTransaksi(String jenis) {
    final data = aktivitas.where((a) => a.jenis == jenis).toList();
    final masuk = jenis == 'Masuk';

    return Padding(
      padding: EdgeInsets.all(pad),
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: () => transaksi(jenis),
              icon: const Icon(Icons.add),
              label: Text(
                masuk ? 'Catat Barang Masuk' : 'Catat Barang Keluar',
              ),
            ),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: data.isEmpty
                ? const Center(child: Text('Belum ada transaksi'))
                : ListView.builder(
                    itemCount: data.length,
                    itemBuilder: (context, i) {
                      final a = data[i];

                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: masuk
                                ? Colors.green.shade50
                                : Colors.orange.shade50,
                            child: Icon(
                              masuk ? Icons.south_west : Icons.north_east,
                              color: masuk ? Colors.green : Colors.orange,
                            ),
                          ),
                          title: Text(a.nama),
                          subtitle: Text(
                            '${formatTanggal(a.tanggal)} • oleh ${a.petugas}'
                            '${a.keterangan.isEmpty ? '' : '\n${a.keterangan}'}',
                          ),
                          isThreeLine: a.keterangan.isNotEmpty,
                          trailing: Text(
                            '${masuk ? '+' : '-'}${a.jumlah}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: masuk ? Colors.green : Colors.red,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  String susunTeksLaporan() {
    final totalStok = barang.fold<int>(0, (s, b) => s + b.stok);
    final masuk = aktivitas
        .where((a) => a.jenis == 'Masuk')
        .fold<int>(0, (s, a) => s + a.jumlah);
    final keluar = aktivitas
        .where((a) => a.jenis == 'Keluar')
        .fold<int>(0, (s, a) => s + a.jumlah);

    final sb = StringBuffer()
      ..writeln('LAPORAN PERSEDIAAN - TOKO MADURA')
      ..writeln('Dicetak: ${formatTanggal(DateTime.now())}')
      ..writeln('Oleh   : ${widget.pengguna.nama}')
      ..writeln('')
      ..writeln('Total stok         : $totalStok')
      ..writeln('Total barang masuk : $masuk')
      ..writeln('Total barang keluar: $keluar')
      ..writeln('')
      ..writeln('RINCIAN STOK');
    for (final b in barang) {
      sb.writeln(
        '- ${b.kode} | ${b.nama} | ${b.kategori} | ${b.stok} ${b.satuan}'
        '${b.stok <= 10 ? '  (MENIPIS)' : ''}',
      );
    }
    sb
      ..writeln('')
      ..writeln('RIWAYAT TRANSAKSI');
    if (aktivitas.isEmpty) sb.writeln('(belum ada transaksi)');
    for (final a in aktivitas) {
      sb.writeln(
        '- ${formatTanggal(a.tanggal)} | ${a.jenis} | ${a.nama} | '
        '${a.jumlah} | ${a.petugas}'
        '${a.keterangan.isEmpty ? '' : ' | ${a.keterangan}'}',
      );
    }
    return sb.toString();
  }

  Widget halamanLaporan() {
    final totalStok = barang.fold<int>(0, (sum, b) => sum + b.stok);
    final totalMasuk = aktivitas
        .where((a) => a.jenis == 'Masuk')
        .fold<int>(0, (sum, a) => sum + a.jumlah);
    final totalKeluar = aktivitas
        .where((a) => a.jenis == 'Keluar')
        .fold<int>(0, (sum, a) => sum + a.jumlah);

    return SingleChildScrollView(
      padding: EdgeInsets.all(pad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Ringkasan Persediaan Barang',
                  style:
                      TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                      ClipboardData(text: susunTeksLaporan()));
                  if (!mounted) return;
                  tampilkanPesan(
                    'Laporan disalin. Tempel ke dokumen lalu cetak.',
                  );
                },
                icon: const Icon(Icons.print_outlined),
                label: const Text('Salin / Cetak'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          kartuStatistik(
              'Total Stok Saat Ini', '$totalStok', Icons.inventory, hijau),
          const SizedBox(height: 12),
          kartuStatistik('Total Barang Masuk', '$totalMasuk',
              Icons.south_west, Colors.green),
          const SizedBox(height: 12),
          kartuStatistik('Total Barang Keluar', '$totalKeluar',
              Icons.north_east, Colors.orange),
          const SizedBox(height: 25),
          const Text(
            'Rincian Stok Barang',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          ...barang.map((b) {
            return Card(
              child: ListTile(
                title: Text(b.nama),
                subtitle: Text('${b.kode} • ${b.kategori}'),
                trailing: Text(
                  '${b.stok} ${b.satuan}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: b.stok <= 10 ? Colors.red : null,
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 20),
          const Text(
            'Riwayat Transaksi',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          if (aktivitas.isEmpty) const Text('Belum ada transaksi.'),
          ...aktivitas.map((a) {
            final masuk = a.jenis == 'Masuk';
            return Card(
              child: ListTile(
                leading: Icon(
                  masuk ? Icons.south_west : Icons.north_east,
                  color: masuk ? Colors.green : Colors.orange,
                ),
                title: Text('${a.nama} (${a.jenis})'),
                subtitle: Text(
                  '${formatTanggal(a.tanggal)} • oleh ${a.petugas}'
                  '${a.keterangan.isEmpty ? '' : ' • ${a.keterangan}'}',
                ),
                trailing: Text(
                  '${masuk ? '+' : '-'}${a.jumlah}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: masuk ? Colors.green : Colors.red,
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget halamanBackup() {
    final adaBackup = db.backupJson != null;

    return SingleChildScrollView(
      padding: EdgeInsets.all(pad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Backup & Restore Data',
            style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          const Text(
            'Buat salinan data persediaan dan pulihkan data dari salinan '
            'yang tersedia. Simpan salinan di tempat terpisah dari aplikasi.',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 25),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.backup_outlined, size: 45, color: hijau),
                  const SizedBox(height: 12),
                  const Text(
                    'Buat Backup Data',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Backup menyimpan barang, kategori, dan riwayat transaksi.',
                  ),
                  const SizedBox(height: 15),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilledButton.icon(
                        onPressed: buatBackup,
                        icon: const Icon(Icons.save_outlined),
                        label: const Text('Buat Backup'),
                      ),
                      OutlinedButton.icon(
                        onPressed: salinBackup,
                        icon: const Icon(Icons.copy_all_outlined),
                        label: const Text('Salin Backup ke Luar Aplikasi'),
                      ),
                      OutlinedButton.icon(
                        onPressed: adaBackup ? lihatBackup : null,
                        icon: const Icon(Icons.visibility_outlined),
                        label: const Text('Lihat Isi Backup'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 5),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.settings_backup_restore,
                      size: 45, color: Colors.orange),
                  const SizedBox(height: 12),
                  const Text(
                    'Pulihkan Data',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    adaBackup
                        ? 'Backup terakhir: ${formatTanggal(db.backupWaktu!)}'
                        : 'Belum ada salinan data di aplikasi.',
                  ),
                  const SizedBox(height: 15),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      OutlinedButton.icon(
                        onPressed: adaBackup ? pulihkanBackup : null,
                        icon: const Icon(Icons.restore),
                        label: const Text('Restore dari Backup Terakhir'),
                      ),
                      OutlinedButton.icon(
                        onPressed: pulihkanDariTeks,
                        icon: const Icon(Icons.content_paste_go_outlined),
                        label: const Text('Restore dari Teks Backup'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Riwayat Backup',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          if (db.logBackup.isEmpty) const Text('Belum ada riwayat backup.'),
          ...db.logBackup.map((log) {
            final ok = log.status == 'Berhasil';
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                ok ? Icons.check_circle_outline : Icons.error_outline,
                color: ok ? Colors.green : Colors.red,
              ),
              title: Text('${log.aksi} ${log.status.toLowerCase()}'),
              subtitle: Text('${formatTanggal(log.waktu)} • ${log.lokasi}'),
            );
          }),
        ],
      ),
    );
  }

  Widget isiHalaman() {
    final judul = menu[halaman].judul;
    switch (judul) {
      case 'Dashboard':
        return dashboard();
      case 'Data Barang':
        return halamanBarang();
      case 'Kategori':
        return halamanKategori();
      case 'Barang Masuk':
        return halamanTransaksi('Masuk');
      case 'Barang Keluar':
        return halamanTransaksi('Keluar');
      case 'Laporan':
        return halamanLaporan();
      case 'Backup & Restore':
        return halamanBackup();
      default:
        return dashboard();
    }
  }

  Widget sidebar({bool drawer = false}) {
    final daftar = menu;

    return Container(
      width: 235,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF174B3B), Color(0xFF23664F)],
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 30),
          const Icon(Icons.storefront_rounded, size: 45, color: Colors.white),
          const SizedBox(height: 12),
          const Text(
            'TOKO MADURA',
            style: TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          const Text(
            'Inventory Management',
            style: TextStyle(color: Colors.white70, fontSize: 11),
          ),
          const SizedBox(height: 35),
          Expanded(
            child: ListView.builder(
              itemCount: daftar.length,
              itemBuilder: (context, i) {
                final aktif = halaman == i;

                return Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Container(
                    decoration: BoxDecoration(
                      color: aktif ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                      leading: Icon(
                        daftar[i].ikon,
                        color: aktif ? hijau : Colors.white70,
                      ),
                      title: Text(
                        daftar[i].judul,
                        style: TextStyle(
                          color: aktif ? hijau : Colors.white,
                          fontWeight:
                              aktif ? FontWeight.bold : FontWeight.w500,
                        ),
                      ),
                      trailing: aktif
                          ? Icon(Icons.chevron_right_rounded,
                              color: hijau, size: 20)
                          : null,
                      onTap: () {
                        setState(() {
                          halaman = i;
                          cariController.clear();
                        });
                        if (drawer) Navigator.pop(context);
                      },
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
              leading: const Icon(Icons.logout, color: Colors.white70),
              title: const Text('Keluar',
                  style: TextStyle(color: Colors.white)),
              onTap: () async {
                final ya = await konfirmasi(
                  'Keluar dari aplikasi?',
                  'Anda akan kembali ke halaman login.',
                  'Keluar',
                );
                if (ya) widget.onLogout();
              },
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(18),
            child: Text(
              'Sistem Informasi Stok Barang',
              style: TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Jaga indeks halaman bila daftar menu berbeda antar-role.
    if (halaman >= menu.length) halaman = 0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 850;

        return Scaffold(
          drawer: desktop ? null : Drawer(child: sidebar(drawer: true)),
          appBar: AppBar(
            leading: desktop
                ? null
                : Builder(
                    builder: (context) => IconButton(
                      icon: const Icon(Icons.menu),
                      onPressed: () => Scaffold.of(context).openDrawer(),
                    ),
                  ),
            title: Text(
              menu[halaman].judul,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            actions: [
              tombolNotifikasi(),
              const SizedBox(width: 8),
              Tooltip(
                message: '${widget.pengguna.nama} (${widget.pengguna.role})',
                child: const CircleAvatar(
                  radius: 18,
                  backgroundColor: Color(0xFFE8F2ED),
                  child: Icon(Icons.person_outline, color: Color(0xFF245C49)),
                ),
              ),
              if (constraints.maxWidth > 500) ...[
                const SizedBox(width: 8),
                Text(widget.pengguna.role,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
              const SizedBox(width: 18),
            ],
          ),
          body: Row(
            children: [
              if (desktop) sidebar(),
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: isiHalaman(),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
