import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/checkin_service.dart';

/// ═══════════════════════════════════════════════════════════════
/// ⚙️ إعدادات الحضور (الأدمن فقط): لكل فرع — الموقع الجغرافي
///    والنطاق، ومواعيد العمل والسماح، وأيام الإجازة الأسبوعية —
///    إضافة إلى العطلات الرسمية لكل الفروع.
/// ═══════════════════════════════════════════════════════════════
class AttendanceSettingsScreen extends StatefulWidget {
  const AttendanceSettingsScreen({super.key});

  @override
  State<AttendanceSettingsScreen> createState() =>
      _AttendanceSettingsScreenState();
}

const _navy = Color(0xFF4B5563);
const _gold = Color(0xFFC9A227);
const _red = Color(0xFFC93B3B);
const _green = Color(0xFF159A66);

const _weekDays = [
  (5, 'الجمعة'),
  (6, 'السبت'),
  (0, 'الأحد'),
  (1, 'الاثنين'),
  (2, 'الثلاثاء'),
  (3, 'الأربعاء'),
  (4, 'الخميس'),
];

class _AttendanceSettingsScreenState extends State<AttendanceSettingsScreen> {
  String _byName() =>
      Provider.of<AuthProvider>(context, listen: false).user?.fullName ?? '';

  List<Map<String, dynamic>> _branches = [];
  List<Map<String, dynamic>> _holidays = [];
  Map<String, dynamic>? _selected;
  bool _loading = true;
  bool _saving = false;

  final _lat = TextEditingController();
  final _lng = TextEditingController();
  final _radius = TextEditingController();
  final _grace = TextEditingController();
  final _holidayName = TextEditingController();
  String? _workStart;
  String? _workEnd;
  Set<int> _offDays = {5};
  DateTime? _holidayDate;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _lat.dispose();
    _lng.dispose();
    _radius.dispose();
    _grace.dispose();
    _holidayName.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final branches = await CheckinService.branchesSettings();
      final holidays = await CheckinService.holidays();
      if (mounted) {
        setState(() {
          _branches = branches;
          _holidays = holidays;
          _loading = false;
          if (branches.isNotEmpty) _selectBranch(branches.first);
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack(CheckinService.errorMessage(e), error: true);
      }
    }
  }

  void _selectBranch(Map<String, dynamic> b) {
    _selected = b;
    _lat.text = b['Latitude']?.toString() ?? '';
    _lng.text = b['Longitude']?.toString() ?? '';
    _radius.text = (b['CheckinRadiusMeters'] ?? 150).toString();
    _grace.text = (b['GraceMinutes'] ?? 15).toString();
    _workStart = b['WorkStart']?.toString();
    _workEnd = b['WorkEnd']?.toString();
    _offDays = (b['WeeklyOffDays']?.toString() ?? '')
        .split(',')
        .map((s) => int.tryParse(s.trim()))
        .whereType<int>()
        .toSet();
    setState(() {});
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

  Future<void> _useMyLocation() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        _snack('خدمة الموقع مغلقة — فعّلها أولًا', error: true);
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        _snack('يحتاج التطبيق إذن الموقع', error: true);
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      setState(() {
        _lat.text = pos.latitude.toStringAsFixed(7);
        _lng.text = pos.longitude.toStringAsFixed(7);
      });
      _snack('تم التقاط موقعك الحالي — قف داخل الفرع عند الحفظ');
    } catch (_) {
      _snack('تعذر تحديد موقعك — حاول مجددًا', error: true);
    }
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

  Future<void> _save() async {
    if (_selected == null || _saving) return;
    final lat = double.tryParse(_lat.text.trim());
    final lng = double.tryParse(_lng.text.trim());
    if ((lat == null) != (lng == null)) {
      _snack('أدخل خط العرض وخط الطول معًا أو اتركهما فارغين', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final sortedOff = _offDays.toList()..sort();
      await CheckinService.updateBranchSettings(
        (_selected!['IDbranch'] as num).toInt(),
        {
          'latitude': lat,
          'longitude': lng,
          'radiusMeters': int.tryParse(_radius.text.trim()) ?? 150,
          'workStart': _workStart,
          'workEnd': _workEnd,
          'graceMinutes': int.tryParse(_grace.text.trim()) ?? 15,
          'weeklyOffDays': sortedOff.join(','),
          'byName': _byName(),
        },
      );
      _snack('تم حفظ إعدادات الفرع');
      final branches = await CheckinService.branchesSettings();
      if (mounted) {
        setState(() {
          _branches = branches;
          final id = (_selected!['IDbranch'] as num).toInt();
          final again = branches.firstWhere(
              (b) => (b['IDbranch'] as num).toInt() == id,
              orElse: () => branches.first);
          _selectBranch(again);
        });
      }
    } catch (e) {
      _snack(CheckinService.errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addHoliday() async {
    if (_holidayDate == null) {
      _snack('اختر تاريخ العطلة أولًا', error: true);
      return;
    }
    final name = _holidayName.text.trim();
    if (name.isEmpty) {
      _snack('أدخل اسم العطلة', error: true);
      return;
    }
    final d = _holidayDate!;
    final ds =
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    try {
      await CheckinService.addHoliday(ds, name, byName: _byName());
      _holidayName.clear();
      setState(() => _holidayDate = null);
      _snack('تمت إضافة العطلة');
      final holidays = await CheckinService.holidays();
      if (mounted) setState(() => _holidays = holidays);
    } catch (e) {
      _snack(CheckinService.errorMessage(e), error: true);
    }
  }

  Future<void> _deleteHoliday(Map<String, dynamic> h) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف عطلة'),
        content: Text('حذف عطلة «${h['HolidayName']}» بتاريخ ${h['HolidayDate']}؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف', style: TextStyle(color: _red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await CheckinService.deleteHoliday((h['HolidayID'] as num).toInt(),
          byName: _byName());
      final holidays = await CheckinService.holidays();
      if (mounted) setState(() => _holidays = holidays);
    } catch (e) {
      _snack(CheckinService.errorMessage(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? const Color(0xFF0E1420) : const Color(0xFFF2F4F9);
    final card = isDark ? const Color(0xFF1A2438) : Colors.white;
    final text = isDark ? Colors.white : const Color(0xFF1F2937);
    final sub = isDark ? const Color(0xFF9DB0CC) : const Color(0xFF5A6B8A);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        elevation: 0,
        foregroundColor: Colors.white,
        toolbarHeight: 78,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
              bottomLeft: Radius.circular(30), bottomRight: Radius.circular(30)),
        ),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF475569), Color(0xFF1E293B)],
            ),
            borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30)),
          ),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('إعدادات الحضور',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
            Text('مواقع الفروع وساعات العمل والعطلات الرسمية',
                style: TextStyle(fontSize: 11.5, color: Colors.white70)),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _navy))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _title('إعدادات الفرع', text),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 14,
                          offset: const Offset(0, 6)),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DropdownButtonFormField<int>(
                        value: _selected == null
                            ? null
                            : (_selected!['IDbranch'] as num).toInt(),
                        decoration: const InputDecoration(
                          labelText: 'الفرع',
                          border: OutlineInputBorder(),
                        ),
                        items: _branches
                            .map((b) => DropdownMenuItem<int>(
                                  value: (b['IDbranch'] as num).toInt(),
                                  child: Text(b['branchName'].toString()),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          _selectBranch(_branches.firstWhere(
                              (b) => (b['IDbranch'] as num).toInt() == v));
                        },
                      ),
                      const SizedBox(height: 16),
                      Text('موقع الفرع الجغرافي',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: text)),
                      const SizedBox(height: 4),
                      Text(
                        'قف داخل الفرع واضغط «استخدام موقعي الحالي»، أو أدخل الإحداثيات يدويًا.',
                        style: TextStyle(fontSize: 11.5, color: sub),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _lat,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true, signed: true),
                              decoration: const InputDecoration(
                                labelText: 'خط العرض',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _lng,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true, signed: true),
                              decoration: const InputDecoration(
                                labelText: 'خط الطول',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _useMyLocation,
                        icon: const Icon(Icons.my_location_rounded, size: 18),
                        label: const Text('استخدام موقعي الحالي'),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _radius,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'نطاق التسجيل (متر)',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _grace,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'سماح التأخير (دقيقة)',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _timeTile(
                              'وقت الحضور',
                              _workStart,
                              () async {
                                final v = await _pickTime(_workStart);
                                setState(() => _workStart = v);
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _timeTile(
                              'وقت الانصراف',
                              _workEnd,
                              () async {
                                final v = await _pickTime(_workEnd);
                                setState(() => _workEnd = v);
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text('أيام الإجازة الأسبوعية',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: text)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _weekDays.map((d) {
                          final selected = _offDays.contains(d.$1);
                          return FilterChip(
                            label: Text(d.$2),
                            selected: selected,
                            selectedColor: _navy,
                            labelStyle: TextStyle(
                              color: selected
                                  ? Colors.white
                                  : (isDark
                                      ? Colors.white70
                                      : const Color(0xFF33415E)),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                            onSelected: (v) => setState(() {
                              if (v) {
                                _offDays.add(d.$1);
                              } else {
                                _offDays.remove(d.$1);
                              }
                            }),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: _saving ? null : _save,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _navy,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          child: _saving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2.5, color: Colors.white),
                                )
                              : const Text('حفظ إعدادات الفرع',
                                  style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                _title('العطلات الرسمية', text),
                const SizedBox(height: 4),
                Text(
                  'في يوم العطلة يظهر للموظف «عطلة رسمية» ولا يُحسب غائبًا.',
                  style: TextStyle(fontSize: 11.5, color: sub),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 14,
                          offset: const Offset(0, 6)),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _holidayName,
                              decoration: const InputDecoration(
                                labelText: 'اسم العطلة',
                                hintText: 'مثال: عيد الفطر',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton(
                            onPressed: () async {
                              final now = DateTime.now();
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _holidayDate ?? now,
                                firstDate: DateTime(now.year - 1),
                                lastDate: DateTime(now.year + 2),
                              );
                              if (picked != null) {
                                setState(() => _holidayDate = picked);
                              }
                            },
                            child: Text(_holidayDate == null
                                ? 'اختيار التاريخ'
                                : '${_holidayDate!.year}-${_holidayDate!.month.toString().padLeft(2, '0')}-${_holidayDate!.day.toString().padLeft(2, '0')}'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _addHoliday,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _gold,
                            foregroundColor: _navy,
                          ),
                          icon: const Icon(Icons.add_rounded, size: 19),
                          label: const Text('إضافة العطلة',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                      if (_holidays.isNotEmpty) const Divider(height: 28),
                      ..._holidays.map((h) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.celebration_rounded,
                                color: _gold, size: 21),
                            title: Text(h['HolidayName'].toString(),
                                style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: text)),
                            subtitle: Text(h['HolidayDate'].toString(),
                                style: TextStyle(fontSize: 11.5, color: sub)),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline_rounded,
                                  color: _red, size: 20),
                              onPressed: () => _deleteHoliday(h),
                            ),
                          )),
                      if (_holidays.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text('لا توجد عطلات مسجلة بعد',
                              style: TextStyle(fontSize: 12, color: sub)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
    );
  }

  Widget _title(String t, Color text) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: _gold,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(t,
            style:
                TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: text)),
      ],
    );
  }

  Widget _timeTile(String label, String? value, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        child: Row(
          children: [
            const Icon(Icons.access_time_rounded, size: 18, color: _navy),
            const SizedBox(width: 8),
            Text(value ?? 'غير مضبوط',
                style: const TextStyle(fontSize: 14)),
          ],
        ),
      ),
    );
  }
}
