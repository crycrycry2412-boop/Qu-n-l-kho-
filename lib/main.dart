import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:intl/intl.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const KhoImeiApp());
}

class KhoImeiApp extends StatelessWidget {
  const KhoImeiApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Quản Lý Kho IMEI',
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue), useMaterial3: true),
      home: const MainHomePage(),
    );
  }
}

class MainHomePage extends StatefulWidget {
  const MainHomePage({super.key});
  @override
  State<MainHomePage> createState() => _MainHomePageState();
}

class _MainHomePageState extends State<MainHomePage> {
  int _selectedIndex = 0;
  @override
  Widget build(BuildContext context) {
    final pages = [const TonKhoPage(), const BanHangPage(), const BaoCaoPage()];
    return Scaffold(
      body: pages[_selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.inventory_2), label: 'Tồn kho'),
          NavigationDestination(icon: Icon(Icons.point_of_sale), label: 'Bán hàng'),
          NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Báo cáo'),
        ],
      ),
    );
  }
}

String formatTien(num amount) => '${NumberFormat('#,###', 'vi_VN').format(amount)} đ';

class TonKhoPage extends StatefulWidget {
  const TonKhoPage({super.key});
  @override
  State<TonKhoPage> createState() => _TonKhoPageState();
}

class _TonKhoPageState extends State<TonKhoPage> {
  String _searchQuery = '';
  final _productsRef = FirebaseFirestore.instance.collection('products');

  void _showNhapHangDialog() {
    final nameCtrl = TextEditingController();
    final imeiCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nhập máy mới vào kho'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Tên máy (VD: iPhone 14 Pro 128G)')),
              Row(
                children: [
                  Expanded(child: TextField(controller: imeiCtrl, decoration: const InputDecoration(labelText: 'Số IMEI / Serial'))),
                  IconButton(
                    icon: const Icon(Icons.qr_code_scanner, color: Colors.blue),
                    onPressed: () async {
                      final code = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()));
                      if (code != null) imeiCtrl.text = code;
                    },
                  )
                ],
              ),
              TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Giá nhập (VNĐ)')),
              TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'Ghi chú (Pin, màu sắc, tình trạng)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          ElevatedButton(
            onPressed: () async {
              final imei = imeiCtrl.text.trim();
              final name = nameCtrl.text.trim();
              final cost = double.tryParse(costCtrl.text.trim()) ?? 0;
              if (imei.isEmpty || name.isEmpty) return;
              final doc = await _productsRef.doc(imei).get();
              if (doc.exists) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Mã IMEI này đã tồn tại!')));
                return;
              }
              await _productsRef.doc(imei).set({
                'name': name, 'imei': imei, 'costPrice': cost, 'sellPrice': 0,
                'note': noteCtrl.text.trim(), 'status': 'in_stock', 'createdAt': FieldValue.serverTimestamp(),
              });
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Lưu kho'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kho Hàng IMEI'), backgroundColor: Theme.of(context).colorScheme.inversePrimary),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Tìm tên máy hoặc số IMEI...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.qr_code_scanner),
                  onPressed: () async {
                    final code = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()));
                    if (code != null) setState(() => _searchQuery = code);
                  },
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _productsRef.where('status', isEqualTo: 'in_stock').snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) return const Center(child: Text('Lỗi tải dữ liệu'));
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                final docs = snapshot.data!.docs.where((d) {
                  final data = d.data() as Map<String, dynamic>;
                  return (data['name'] ?? '').toString().toLowerCase().contains(_searchQuery) ||
                      (data['imei'] ?? '').toString().toLowerCase().contains(_searchQuery);
                }).toList();
                if (docs.isEmpty) return const Center(child: Text('Chưa có máy nào trong kho'));
                return ListView.builder(
                  itemCount: docs.length,
                  itemBuilder: (ctx, i) {
                    final item = docs[i].data() as Map<String, dynamic>;
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      child: ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.phone_android)),
                        title: Text(item['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('IMEI: ${item['imei']}\nGhi chú: ${item['note'] ?? ''}'),
                        trailing: Text(formatTien(item['costPrice'] ?? 0), style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)),
                        isThreeLine: true,
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(onPressed: _showNhapHangDialog, icon: const Icon(Icons.add), label: const Text('Nhập máy')),
    );
  }
}
class BanHangPage extends StatefulWidget {
  const BanHangPage({super.key});
  @override
  State<BanHangPage> createState() => _BanHangPageState();
}

class _BanHangPageState extends State<BanHangPage> {
  final _imeiCtrl = TextEditingController();
  final _sellPriceCtrl = TextEditingController();
  final _customerCtrl = TextEditingController();
  Map<String, dynamic>? _selectedProduct;
  bool _isLoading = false;

  Future<void> _timMayTheoImei(String imei) async {
    if (imei.trim().isEmpty) return;
    setState(() => _isLoading = true);
    final doc = await FirebaseFirestore.instance.collection('products').doc(imei.trim()).get();
    setState(() {
      _isLoading = false;
      if (doc.exists && doc['status'] == 'in_stock') {
        _selectedProduct = doc.data();
      } else {
        _selectedProduct = null;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Không tìm thấy IMEI này trong kho hoặc máy đã bán!')));
      }
    });
  }

  Future<void> _xacNhanBan() async {
    if (_selectedProduct == null) return;
    final sellPrice = double.tryParse(_sellPriceCtrl.text.trim()) ?? 0;
    if (sellPrice <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vui lòng nhập giá bán hợp lệ!')));
      return;
    }
    final imei = _selectedProduct!['imei'];
    final profit = sellPrice - ((_selectedProduct!['costPrice'] ?? 0) as num);
    await FirebaseFirestore.instance.collection('products').doc(imei).update({
      'status': 'sold', 'sellPrice': sellPrice, 'profit': profit,
      'customer': _customerCtrl.text.trim(), 'soldAt': FieldValue.serverTimestamp(),
    });
    setState(() { _selectedProduct = null; _imeiCtrl.clear(); _sellPriceCtrl.clear(); _customerCtrl.clear(); });
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Đã xuất bán thành công! Lãi: ${formatTien(profit)}')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Xuất Bán Theo IMEI'), backgroundColor: Theme.of(context).colorScheme.inversePrimary),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            Row(
              children: [
                Expanded(child: TextField(controller: _imeiCtrl, decoration: const InputDecoration(labelText: 'Nhập hoặc quét IMEI máy bán', border: OutlineInputBorder()))),
                const SizedBox(width: 8),
                IconButton.filled(
                  icon: const Icon(Icons.qr_code_scanner),
                  onPressed: () async {
                    final code = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()));
                    if (code != null) { _imeiCtrl.text = code; _timMayTheoImei(code); }
                  },
                ),
                const SizedBox(width: 8),
                ElevatedButton(onPressed: () => _timMayTheoImei(_imeiCtrl.text), child: const Text('Tìm')),
              ],
            ),
            const SizedBox(height: 20),
            if (_isLoading) const Center(child: CircularProgressIndicator()),
            if (_selectedProduct != null) ...[
              Card(
                color: Colors.blue.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_selectedProduct!['name'], style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Text('IMEI: ${_selectedProduct!['imei']}'),
                      Text('Giá vốn nhập: ${formatTien(_selectedProduct!['costPrice'])}'),
                      Text('Ghi chú: ${_selectedProduct!['note'] ?? ''}'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(controller: _sellPriceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Giá bán cho khách (VNĐ)', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: _customerCtrl, decoration: const InputDecoration(labelText: 'Tên / SĐT khách hàng (Tùy chọn)', border: OutlineInputBorder())),
              const SizedBox(height: 20),
              FilledButton.icon(onPressed: _xacNhanBan, icon: const Icon(Icons.check_circle), label: const Text('XÁC NHẬN XUẤT BÁN', style: TextStyle(fontSize: 16))),
            ]
          ],
        ),
      ),
    );
  }
}

class BaoCaoPage extends StatelessWidget {
  const BaoCaoPage({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Báo Cáo Doanh Thu & Lãi'), backgroundColor: Theme.of(context).colorScheme.inversePrimary),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('products').snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          int inStockCount = 0; num totalInventoryValue = 0; int soldCount = 0; num totalRevenue = 0; num totalProfit = 0;
          final soldList = <Map<String, dynamic>>[];
          for (var doc in snapshot.data!.docs) {
            final data = doc.data() as Map<String, dynamic>;
            if (data['status'] == 'in_stock') { inStockCount++; totalInventoryValue += (data['costPrice'] ?? 0) as num; }
            else if (data['status'] == 'sold') { soldCount++; totalRevenue += (data['sellPrice'] ?? 0) as num; totalProfit += (data['profit'] ?? 0) as num; soldList.add(data); }
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(child: _StatCard(title: 'Tồn kho ($inStockCount máy)', value: formatTien(totalInventoryValue), color: Colors.orange)),
                  const SizedBox(width: 10),
                  Expanded(child: _StatCard(title: 'Đã bán ($soldCount máy)', value: formatTien(totalRevenue), color: Colors.blue)),
                ],
              ),
              const SizedBox(height: 10),
              _StatCard(title: 'TỔNG LỢI NHUẬN THU ĐƯỢC', value: formatTien(totalProfit), color: Colors.green),
              const SizedBox(height: 20),
              const Text('Lịch sử máy đã bán:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const Divider(),
              ...soldList.map((item) => ListTile(
                    title: Text(item['name'] ?? ''),
                    subtitle: Text('IMEI: ${item['imei']} • Khách: ${item['customer'] ?? 'Lẻ'}'),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(formatTien(item['sellPrice'] ?? 0), style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text('Lãi: ${formatTien(item['profit'] ?? 0)}', style: const TextStyle(color: Colors.green, fontSize: 12)),
                      ],
                    ),
                  )),
            ],
          );
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title; final String value; final Color color;
  const _StatCard({required this.title, required this.value, required this.color});
  @override
  Widget build(BuildContext context) {
    return Card(
      color: color.withValues(alpha: 0.1),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
    );
  }
}

class BarcodeScannerScreen extends StatelessWidget {
  const BarcodeScannerScreen({super.key});
  @override
  Widget build(BuildContext context) {
    bool isScanned = false;
    return Scaffold(
      appBar: AppBar(title: const Text('Quét mã vạch / IMEI')),
      body: MobileScanner(
        onDetect: (capture) {
          if (isScanned) return;
          final barcodes = capture.barcodes;
          if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
            isScanned = true;
            Navigator.pop(context, barcodes.first.rawValue);
          }
        },
      ),
    );
  }
}
