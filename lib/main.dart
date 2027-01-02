import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const QuanLyKhoApp());
}

class QuanLyKhoApp extends StatelessWidget {
  const QuanLyKhoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Quản Lý Kho IMEI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      home: const DanhSachKhoScreen(),
    );
  }
}

class DanhSachKhoScreen extends StatefulWidget {
  const DanhSachKhoScreen({super.key});

  @override
  State<DanhSachKhoScreen> createState() => _DanhSachKhoScreenState();
}

class _DanhSachKhoScreenState extends State<DanhSachKhoScreen> {
  String _tuKhoaTimKiem = '';
  String _boLocTrangThai = 'Tất cả';

  String _formatTien(num tien) {
    return '${tien.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.')} đ';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quản Lý Kho & IMEI'),
        backgroundColor: Colors.blue.shade700,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Tìm theo tên máy hoặc số IMEI...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
              onChanged: (val) => setState(() => _tuKhoaTimKiem = val.toLowerCase()),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: ['Tất cả', 'Tồn kho', 'Đã bán'].map((trangThai) {
                final isSelected = _boLocTrangThai == trangThai;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(trangThai),
                    selected: isSelected,
                    onSelected: (_) => setState(() => _boLocTrangThai = trangThai),
                  ),
                );
              }).toList(),
            ),
          ),
          const Divider(),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('san_pham')
                  .orderBy('ngayTao', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) return const Center(child: Text('Lỗi tải dữ liệu'));
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

                final docs = snapshot.data!.docs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final ten = (data['tenMay'] ?? '').toString().toLowerCase();
                  final imei = (data['imei'] ?? '').toString().toLowerCase();
                  final trangThai = data['trangThai'] ?? 'Tồn kho';

                  final khopTuKhoa = ten.contains(_tuKhoaTimKiem) || imei.contains(_tuKhoaTimKiem);
                  final khopTrangThai = _boLocTrangThai == 'Tất cả' || trangThai == _boLocTrangThai;
                  return khopTuKhoa && khopTrangThai;
                }).toList();

                num tongVonTon = 0;
                num tongLoiNhuan = 0;
                int soLuongTon = 0;

                for (var doc in snapshot.data!.docs) {
                  final d = doc.data() as Map<String, dynamic>;
                  if (d['trangThai'] == 'Tồn kho') {
                    soLuongTon++;
                    tongVonTon += (d['giaNhap'] ?? 0);
                  }
                  tongLoiNhuan += (d['loiNhuan'] ?? 0);
                }

                return Column(
                  children: [
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          Column(
                            children: [
                              const Text('Tồn kho', style: TextStyle(fontSize: 12)),
                              Text('$soLuongTon máy', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            ],
                          ),
                          Column(
                            children: [
                              const Text('Vốn tồn', style: TextStyle(fontSize: 12)),
                              Text(_formatTien(tongVonTon), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.orange)),
                            ],
                          ),
                          Column(
                            children: [
                              const Text('Tổng lãi', style: TextStyle(fontSize: 12)),
                              Text(_formatTien(tongLoiNhuan), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.green)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: docs.isEmpty
                          ? const Center(child: Text('Không có sản phẩm nào'))
                          : ListView.builder(
                              itemCount: docs.length,
                              itemBuilder: (context, index) {
                                final doc = docs[index];
                                final data = doc.data() as Map<String, dynamic>;
                                final daBan = data['trangThai'] == 'Đã bán';

                                return Card(
                                  margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  child: ListTile(
                                    title: Text(data['tenMay'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('IMEI: ${data['imei']}'),
                                        Text('Nhập: ${_formatTien(data['giaNhap'] ?? 0)} | Bán dự kiến: ${_formatTien(data['giaBanDuKien'] ?? 0)}'),
                                        if (daBan)
                                          Text(
                                            'Đã bán: ${_formatTien(data['giaBanThucTe'] ?? 0)} (Lãi: ${_formatTien(data['loiNhuan'] ?? 0)})',
                                            style: const TextStyle(color: Colors.green, fontWeight: FontWeight.w600),
                                          ),
                                      ],
                                    ),
                                    trailing: Chip(
                                      label: Text(
                                        data['trangThai'] ?? 'Tồn kho',
                                        style: const TextStyle(color: Colors.white, fontSize: 12),
                                      ),
                                      backgroundColor: daBan ? Colors.grey : Colors.green,
                                    ),
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => ChiTietSanPhamScreen(docId: doc.id, data: data),
                                        ),
                                      );
                                    },
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ThemSuaSanPhamScreen()),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('Nhập máy'),
      ),
    );
  }
}
class ChiTietSanPhamScreen extends StatelessWidget {
  final String docId;
  final Map<String, dynamic> data;

  const ChiTietSanPhamScreen({super.key, required this.docId, required this.data});

  String _formatTien(num tien) {
    return '${tien.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.')} đ';
  }

  void _hienDialogBanHang(BuildContext context) {
    final giaBanController = TextEditingController(text: (data['giaBanDuKien'] ?? 0).toString());
    final ghiChuBanController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận bán máy'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: giaBanController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Giá bán thực tế (VNĐ)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ghiChuBanController,
              decoration: const InputDecoration(labelText: 'Ghi chú khách / Bảo hành'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          ElevatedButton(
            onPressed: () async {
              final giaBanThucTe = num.tryParse(giaBanController.text) ?? 0;
              final giaNhap = data['giaNhap'] ?? 0;
              final loiNhuan = giaBanThucTe - giaNhap;

              await FirebaseFirestore.instance.collection('san_pham').doc(docId).update({
                'trangThai': 'Đã bán',
                'giaBanThucTe': giaBanThucTe,
                'loiNhuan': loiNhuan,
                'ghiChuBan': ghiChuBanController.text,
                'ngayBan': FieldValue.serverTimestamp(),
              });

              if (context.mounted) {
                Navigator.pop(ctx);
                Navigator.pop(context);
              }
            },
            child: const Text('Chốt đơn'),
          ),
        ],
      ),
    );
  }

  void _hienDialogHoanTra(BuildContext context) {
    final phiKhauTruController = TextEditingController(text: '0');
    final lyDoTraController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hoàn trả / Nhập lại máy'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Khách đã mua: ${_formatTien(data['giaBanThucTe'] ?? 0)}'),
            const SizedBox(height: 10),
            TextField(
              controller: phiKhauTruController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Phí khấu trừ / Phí nhập lại (VNĐ)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: lyDoTraController,
              decoration: const InputDecoration(labelText: 'Tình trạng máy khi trả lại'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () async {
              final phiKhauTru = num.tryParse(phiKhauTruController.text) ?? 0;
              final tinhTrangMoi = '${data['tinhTrang'] ?? ''} | Trả lại: ${lyDoTraController.text}';

              await FirebaseFirestore.instance.collection('san_pham').doc(docId).update({
                'trangThai': 'Tồn kho',
                'loiNhuan': phiKhauTru,
                'tinhTrang': tinhTrangMoi,
                'giaBanThucTe': 0,
              });

              if (context.mounted) {
                Navigator.pop(ctx);
                Navigator.pop(context);
              }
            },
            child: const Text('Xác nhận hoàn trả', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final daBan = data['trangThai'] == 'Đã bán';

    return Scaffold(
      appBar: AppBar(
        title: Text(data['tenMay'] ?? 'Chi tiết máy'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) => ThemSuaSanPhamScreen(docId: docId, dataCu: data),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: () async {
              await FirebaseFirestore.instance.collection('san_pham').doc(docId).delete();
              if (context.mounted) Navigator.pop(context);
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            ListTile(title: const Text('Số IMEI / Serial'), subtitle: Text(data['imei'] ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
            ListTile(title: const Text('Trạng thái'), subtitle: Text(data['trangThai'] ?? '')),
            ListTile(title: const Text('Giá nhập'), subtitle: Text(_formatTien(data['giaNhap'] ?? 0))),
            ListTile(title: const Text('Giá bán dự kiến'), subtitle: Text(_formatTien(data['giaBanDuKien'] ?? 0))),
            if (daBan) ...[
              ListTile(title: const Text('Giá bán thực tế'), subtitle: Text(_formatTien(data['giaBanThucTe'] ?? 0))),
              ListTile(title: const Text('Lợi nhuận thực tế'), subtitle: Text(_formatTien(data['loiNhuan'] ?? 0), style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold))),
              ListTile(title: const Text('Ghi chú bán hàng'), subtitle: Text(data['ghiChuBan'] ?? 'Không có')),
            ],
            ListTile(title: const Text('Tình trạng máy / Ngoại hình'), subtitle: Text(data['tinhTrang'] ?? 'Không có ghi chú')),
            const SizedBox(height: 20),
            if (!daBan)
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green, padding: const EdgeInsets.all(14)),
                onPressed: () => _hienDialogBanHang(context),
                icon: const Icon(Icons.sell, color: Colors.white),
                label: const Text('BÁN MÁY NÀY', style: TextStyle(color: Colors.white, fontSize: 16)),
              )
            else
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, padding: const EdgeInsets.all(14)),
                onPressed: () => _hienDialogHoanTra(context),
                icon: const Icon(Icons.assignment_return, color: Colors.white),
                label: const Text('KHÁCH HOÀN TRẢ MÁY', style: TextStyle(color: Colors.white, fontSize: 16)),
              ),
          ],
        ),
      ),
    );
  }
}
class ThemSuaSanPhamScreen extends StatefulWidget {
  final String? docId;
  final Map<String, dynamic>? dataCu;

  const ThemSuaSanPhamScreen({super.key, this.docId, this.dataCu});

  @override
  State<ThemSuaSanPhamScreen> createState() => _ThemSuaSanPhamScreenState();
}

class _ThemSuaSanPhamScreenState extends State<ThemSuaSanPhamScreen> {
  final _tenCtrl = TextEditingController();
  final _imeiCtrl = TextEditingController();
  final _giaNhapCtrl = TextEditingController();
  final _giaBanCtrl = TextEditingController();
  final _tinhTrangCtrl = TextEditingController();
  bool _dangLuu = false;

  @override
  void initState() {
    super.initState();
    if (widget.dataCu != null) {
      _tenCtrl.text = widget.dataCu!['tenMay'] ?? '';
      _imeiCtrl.text = widget.dataCu!['imei'] ?? '';
      _giaNhapCtrl.text = (widget.dataCu!['giaNhap'] ?? '').toString();
      _giaBanCtrl.text = (widget.dataCu!['giaBanDuKien'] ?? '').toString();
      _tinhTrangCtrl.text = widget.dataCu!['tinhTrang'] ?? '';
    }
  }

  Future<void> _quetIMEI() async {
    String? res = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (res != null && res.isNotEmpty) {
      setState(() => _imeiCtrl.text = res);
    }
  }

  Future<void> _luuSanPham() async {
    if (_tenCtrl.text.trim().isEmpty || _imeiCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập Tên máy và Số IMEI!')),
      );
      return;
    }

    setState(() => _dangLuu = true);

    final duLieu = <String, dynamic>{
      'tenMay': _tenCtrl.text.trim(),
      'imei': _imeiCtrl.text.trim(),
      'giaNhap': num.tryParse(_giaNhapCtrl.text.trim()) ?? 0,
      'giaBanDuKien': num.tryParse(_giaBanCtrl.text.trim()) ?? 0,
      'tinhTrang': _tinhTrangCtrl.text.trim(),
    };

    try {
      final col = FirebaseFirestore.instance.collection('san_pham');
      if (widget.docId == null) {
        duLieu['trangThai'] = 'Tồn kho';
        duLieu['ngayTao'] = FieldValue.serverTimestamp();
        await col.add(duLieu);
      } else {
        await col.doc(widget.docId).update(duLieu);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi lưu dữ liệu: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _dangLuu = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final laSua = widget.docId != null;
    return Scaffold(
      appBar: AppBar(title: Text(laSua ? 'Sửa thông tin máy' : 'Nhập máy mới')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            TextField(
              controller: _tenCtrl,
              decoration: const InputDecoration(
                labelText: 'Tên máy (VD: iPhone 15 Pro Max)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _imeiCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Số IMEI / Serial',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _quetIMEI,
                  icon: const Icon(Icons.qr_code_scanner),
                  tooltip: 'Quét mã vạch IMEI',
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _giaNhapCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Giá nhập (VNĐ)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _giaBanCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Giá bán dự kiến (VNĐ)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _tinhTrangCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Tình trạng máy / Ngoại hình / Pin',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.all(16),
                backgroundColor: Colors.blue,
              ),
              onPressed: _dangLuu ? null : _luuSanPham,
              child: _dangLuu
                  ? const CircularProgressIndicator(color: Colors.white)
                  : Text(
                      laSua ? 'CẬP NHẬT THÔNG TIN' : 'LƯU VÀO KHO',
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class BarcodeScannerScreen extends StatefulWidget {
  const BarcodeScannerScreen({super.key});

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  bool _daQuetXong = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Quét mã vạch IMEI')),
      body: MobileScanner(
        onDetect: (capture) {
          if (_daQuetXong) return;
          final barcodes = capture.barcodes;
          if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
            _daQuetXong = true;
            Navigator.pop(context, barcodes.first.rawValue);
          }
        },
      ),
    );
  }
}
