import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';
import '../services/checkin_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🙋 طلب إذن — الموظف يطلب (تأخير صباحي / انصراف مبكر / خروج
///    مؤقت) ويرى حالة طلباته. المدير يعتمد أو يرفض من شاشته.
/// ═══════════════════════════════════════════════════════════════
class PermissionRequestScreen extends StatefulWidget {
  final int empId;
  final int initialTab;

  const PermissionRequestScreen({
    super.key,
    required this.empId,
    this.initialTab = 0,
  });

  @override
  State<PermissionRequestScreen> createState() =>
      _PermissionRequestScreenState();
}

const _navy = Color(0xFF16233F);
const _gold = Color(0xFFC9A227);
const _red = Color(0xFFC93B3B);
const _green = Color(0xFF159A66);

const permTypeLabels = <String, String>{
  'late_morning': 'تأخير صباحي',
  'early_leave': 'انصراف مبكر',
  'temp_exit': 'خروج مؤقت',
};

String _fmtDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class _PermissionRequestScreenState extends State<PermissionRequestScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  String _type = 'late_morning';
  DateTime _date = DateTime.now();
  String? _fromTime;
  String? _toTime;
  final _reason = TextEditingController();
  bool _sending = false;

  List<Map<String, dynamic>> _mine = [];
  bool _loadingMine = true;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
        length: 2, vsync: this, initialIndex: widget.initialTab);
    _tabs.addListener(() {
      if (_tabs.index == 1) _loadMine();
    });
    if (widget.initialTab == 1) _loadMine();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _loadMine() async {
    setState(() => _loadingMine = true);
    try {
      final rows = await CheckinService.myPermissions(widget.empId);
      if (mounted) {
        setState(() {
          _mine = rows;
          _loadingMine = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMine = false);
    }
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, textAlign: TextAlign.center),
        backgroundColor: error ? _red : _green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  Future<String?> _pickTime(String? current) async {
    TimeOfDay initial = const TimeOfDay(hour: 8, minute: 0);
    if (current != null && current.contains(':')) {
      final p = current.split(':');
      initial = TimeOfDay(
          hour: int.tryParse(p[0]) ?? 8, minute: int.tryParse(p[1]) ?? 0);
    }
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return current;
    return '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _submit() async {
    if (_fromTime == null) {
      _snack(
          _type == 'early_leave'
              ? 'اختر وقت المغادرة أولًا'
              : _type == 'temp_exit'
                  ? 'اختر وقت الخروج أولًا'
                  : 'اختر وقت وصولك المتوقع أولًا',
          error: true);
      return;
    }
    if (_type == 'temp_exit' && _toTime == null) {
      _snack('اختر وقت العودة أولًا', error: true);
      return;
    }
    if (_reason.text.trim().isEmpty) {
      _snack('سبب الإذن إلزامي', error: true);
      return;
    }
    setState(() => _sending = true);
    try {
      await CheckinService.createPermission({
        'empId': widget.empId,
        'date': _fmtDate(_date),
        'type': _type,
        'fromTime': _fromTime,
        'toTime': _type == 'temp_exit' ? _toTime : null,
        'reason': _reason.text.trim(),
      });
      _snack('تم إرسال طلب الإذن إلى مديرك');
      _reason.clear();
      setState(() {
        _fromTime = null;
        _toTime = null;
      });
      _tabs.animateTo(1);
      _loadMine();
    } catch (e) {
      _snack(CheckinService.errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF0E1420) : const Color(0xFFF2F4F9);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        title: const Text('طلب إذن', style: TextStyle(fontSize: 16)),
        bottom: TabBar(
          controller: _tabs,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          indicatorColor: _gold,
          tabs: const [
            Tab(text: 'طلب جديد'),
            Tab(text: 'طلباتي'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _formTab(isDark),
          _mineTab(isDark),
        ],
      ),
    );
  }

  Widget _formTab(bool isDark) {
    final card = isDark ? const Color(0xFF1A2438) : Colors.white;
    final text = isDark ? Colors.white : const Color(0xFF1F2937);
    final sub = isDark ? const Color(0xFF9DB0CC) : const Color(0xFF5A6B8A);

    final fromLabel = _type == 'early_leave'
        ? 'وقت المغادرة'
        : _type == 'temp_exit'
            ? 'وقت الخروج'
            : 'وقت الوصول المتوقع';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('نوع الإذن',
                  style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.bold, color: text)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: permTypeLabels.entries.map((e) {
                  final selected = _type == e.key;
                  return ChoiceChip(
                    label: Text(e.value),
                    selected: selected,
                    onSelected: (_) => setState(() {
                      _type = e.key;
                      _fromTime = null;
                      _toTime = null;
                    }),
                    selectedColor: _navy,
                    labelStyle: TextStyle(
                      color: selected
                          ? Colors.white
                          : (isDark
                              ? Colors.white70
                              : const Color(0xFF33415E)),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _fieldTile(
                      'التاريخ',
                      _fmtDate(_date),
                      Icons.event_rounded,
                      () async {
                        final now = DateTime.now();
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _date,
                          firstDate: DateTime(now.year, now.month, now.day - 1),
                          lastDate: DateTime(now.year + 1),
                        );
                        if (picked != null) setState(() => _date = picked);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _fieldTile(
                      fromLabel,
                      _fromTime ?? 'اختيار',
                      Icons.access_time_rounded,
                      () async {
                        final v = await _pickTime(_fromTime);
                        setState(() => _fromTime = v);
                      },
                    ),
                  ),
                ],
              ),
              if (_type == 'temp_exit') ...[
                const SizedBox(height: 12),
                _fieldTile(
                  'وقت العودة',
                  _toTime ?? 'اختيار',
                  Icons.access_time_rounded,
                  () async {
                    final v = await _pickTime(_toTime);
                    setState(() => _toTime = v);
                  },
                ),
              ],
              const SizedBox(height: 16),
              TextField(
                controller: _reason,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'سبب الإذن *',
                  hintText: 'اكتب سببًا واضحًا لمديرك',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _sending ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _navy,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13)),
                  ),
                  icon: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.5, color: Colors.white),
                        )
                      : const Icon(Icons.send_rounded, size: 19),
                  label: const Text('إرسال الطلب',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'يصل الطلب إلى مديرك فورًا، ويصلك إشعار عند الاعتماد أو الرفض. الإذن المعتمد يُعفيك من تأخير ذلك اليوم.',
                style: TextStyle(fontSize: 11, color: sub),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _fieldTile(
      String label, String value, IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        child: Row(
          children: [
            Icon(icon, size: 17, color: _navy),
            const SizedBox(width: 7),
            Text(value, style: const TextStyle(fontSize: 13.5)),
          ],
        ),
      ),
    );
  }

  Widget _mineTab(bool isDark) {
    final card = isDark ? const Color(0xFF1A2438) : Colors.white;
    final text = isDark ? Colors.white : const Color(0xFF1F2937);
    final sub = isDark ? const Color(0xFF9DB0CC) : const Color(0xFF5A6B8A);

    if (_loadingMine) {
      return const Center(child: CircularProgressIndicator(color: _navy));
    }
    if (_mine.isEmpty) {
      return Center(
        child: Text('لا توجد طلبات سابقة',
            style: TextStyle(fontSize: 13, color: sub)),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _mine.length,
      itemBuilder: (context, i) {
        final r = _mine[i];
        final status = (r['Status'] ?? 'pending').toString();
        final (label, color) = switch (status) {
          'approved' => ('معتمد', _green),
          'rejected' => ('مرفوض', _red),
          _ => ('قيد الانتظار', _gold),
        };
        final times = [
          if (r['FromTime'] != null) 'من ${r['FromTime']}',
          if (r['ToTime'] != null) 'إلى ${r['ToTime']}',
        ].join(' • ');
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      permTypeLabels[r['PermType']] ?? 'إذن',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: text),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.13),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(label,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: color)),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                '${r['RequestDate']}${times.isNotEmpty ? ' • $times' : ''}',
                style: TextStyle(fontSize: 12, color: sub),
              ),
              const SizedBox(height: 4),
              Text('السبب: ${r['Reason']}',
                  style: TextStyle(fontSize: 12.5, color: text)),
              if (status != 'pending' &&
                  (r['DecidedBy'] ?? '').toString().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('بواسطة: ${r['DecidedBy']}',
                      style: TextStyle(fontSize: 11.5, color: sub)),
                ),
            ],
          ),
        );
      },
    );
  }
}
