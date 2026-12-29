import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

void main() => runApp(const ButceApp());

class ButceApp extends StatelessWidget {
  const ButceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bütçe Takip',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const AnaSayfa(),
    );
  }
}

class Islem {
  final String id;
  final String tur; // 'gelir' veya 'gider'
  final String kategori;
  final double tutar;
  final String aciklama;
  final DateTime tarih;

  Islem({
    required this.id,
    required this.tur,
    required this.kategori,
    required this.tutar,
    required this.aciklama,
    required this.tarih,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'tur': tur,
        'kategori': kategori,
        'tutar': tutar,
        'aciklama': aciklama,
        'tarih': tarih.toIso8601String(),
      };

  factory Islem.fromJson(Map<String, dynamic> j) => Islem(
        id: j['id'],
        tur: j['tur'],
        kategori: j['kategori'],
        tutar: (j['tutar'] as num).toDouble(),
        aciklama: j['aciklama'] ?? '',
        tarih: DateTime.parse(j['tarih']),
      );
}

class AnaSayfa extends StatefulWidget {
  const AnaSayfa({super.key});

  @override
  State<AnaSayfa> createState() => _AnaSayfaState();
}

class _AnaSayfaState extends State<AnaSayfa> {
  List<Islem> islemler = [];
  bool yukleniyor = true;

  final gelirKategorileri = ['Maaş', 'Ek Gelir', 'Diğer'];
  final giderKategorileri = ['Fatura', 'Alışveriş', 'Ödeme', 'Diğer'];

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString('islemler');
    if (data != null) {
      final liste = jsonDecode(data) as List;
      islemler = liste.map((e) => Islem.fromJson(e)).toList();
      islemler.sort((a, b) => b.tarih.compareTo(a.tarih));
    }
    setState(() => yukleniyor = false);
  }

  Future<void> _kaydet() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'islemler',
      jsonEncode(islemler.map((e) => e.toJson()).toList()),
    );
  }

  double get toplamGelir =>
      islemler.where((e) => e.tur == 'gelir').fold(0.0, (s, e) => s + e.tutar);

  double get toplamGider =>
      islemler.where((e) => e.tur == 'gider').fold(0.0, (s, e) => s + e.tutar);

  double get bakiye => toplamGelir - toplamGider;

  Future<void> _islemEkleDialog(String tur) async {
    final kategoriListesi = tur == 'gelir' ? gelirKategorileri : giderKategorileri;
    String secilenKategori = kategoriListesi.first;
    final tutarCtrl = TextEditingController();
    final aciklamaCtrl = TextEditingController();

    final sonuc = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: Text(tur == 'gelir' ? 'Gelir Ekle' : 'Gider Ekle'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: secilenKategori,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: kategoriListesi
                      .map((k) => DropdownMenuItem(value: k, child: Text(k)))
                      .toList(),
                  onChanged: (v) => setStateDialog(() => secilenKategori = v!),
                ),
                TextField(
                  controller: tutarCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Tutar (₺)',
                    hintText: 'Örn: 1500',
                  ),
                ),
                TextField(
                  controller: aciklamaCtrl,
                  decoration: const InputDecoration(labelText: 'Açıklama (opsiyonel)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('İptal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );

    if (sonuc == true) {
      final tutar = double.tryParse(tutarCtrl.text.replaceAll(',', '.'));
      if (tutar == null || tutar <= 0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Geçerli bir tutar girin')),
          );
        }
        return;
      }
      final yeni = Islem(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        tur: tur,
        kategori: secilenKategori,
        tutar: tutar,
        aciklama: aciklamaCtrl.text.trim(),
        tarih: DateTime.now(),
      );
      setState(() => islemler.insert(0, yeni));
      await _kaydet();
    }
  }

  Future<void> _sil(Islem islem) async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sil'),
        content: Text(
          '${islem.kategori} - ${_para(islem.tutar)} kaydı silinsin mi?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (onay == true) {
      setState(() => islemler.remove(islem));
      await _kaydet();
    }
  }

  String _para(double v) {
    final f = NumberFormat.currency(locale: 'tr_TR', symbol: '₺', decimalDigits: 2);
    return f.format(v);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bütçe Takip'),
        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      ),
      body: yukleniyor
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _ozetKart(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _islemEkleDialog('gelir'),
                          icon: const Icon(Icons.add),
                          label: const Text('Gelir Ekle'),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.green.shade600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _islemEkleDialog('gider'),
                          icon: const Icon(Icons.remove),
                          label: const Text('Gider Ekle'),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.red.shade600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: islemler.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Henüz işlem yok.\nGelir veya gider ekleyerek başla.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ListView.separated(
                          itemCount: islemler.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (ctx, i) {
                            final e = islemler[i];
                            final gelirMi = e.tur == 'gelir';
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor:
                                    (gelirMi ? Colors.green : Colors.red)
                                        .withOpacity(0.15),
                                child: Icon(
                                  gelirMi ? Icons.arrow_downward : Icons.arrow_upward,
                                  color: gelirMi ? Colors.green : Colors.red,
                                ),
                              ),
                              title: Text(e.kategori),
                              subtitle: Text(
                                '${DateFormat('dd.MM.yyyy HH:mm').format(e.tarih)}${e.aciklama.isNotEmpty ? ' • ${e.aciklama}' : ''}',
                              ),
                              trailing: Text(
                                '${gelirMi ? '+' : '-'}${_para(e.tutar)}',
                                style: TextStyle(
                                  color: gelirMi ? Colors.green : Colors.red,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              onLongPress: () => _sil(e),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }

  Widget _ozetKart() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Toplam Bakiye', style: TextStyle(fontSize: 14)),
          const SizedBox(height: 4),
          Text(
            _para(bakiye),
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Gelir', style: TextStyle(fontSize: 12)),
                    Text(
                      _para(toplamGelir),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.green,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Gider', style: TextStyle(fontSize: 12)),
                    Text(
                      _para(toplamGider),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.red,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
