import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../links.dart';
import '../state/session.dart';
import '../widgets/common.dart';
import 'people_screens.dart';
import 'ai_staff_screens.dart';

Future<void> _launch(BuildContext context, String url) async {
  if (!await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication) && context.mounted) {
    showMessage(context, 'تعذر فتح التطبيق المناسب على الهاتف', error: true);
  }
}

String _pct(Object? v) => v == null ? '—' : '${(v as num).toStringAsFixed(v % 1 == 0 ? 0 : 1)}%';

// --------------------------------------------------------------------------- a course's students

/// The teacher's roster: each student's absence and submitted work, then their full report.
class CourseStudentsScreen extends StatefulWidget {
  const CourseStudentsScreen({super.key, required this.courseId, required this.title});
  final int courseId;
  final String title;

  @override
  State<CourseStudentsScreen> createState() => _CourseStudentsScreenState();
}

class _CourseStudentsScreenState extends State<CourseStudentsScreen> {
  String _q = '';
  String _sort = 'name'; // name | absence | work

  @override
  Widget build(BuildContext context) {
    final s = context.read<Session>();
    return Scaffold(
      appBar: AppBar(title: Text('طلبة ${widget.title}'), actions: [
        IfStaffAi(
          child: IconButton(
            icon: const Icon(Icons.auto_awesome),
            tooltip: 'تحليل ذكي للمقرر',
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => CourseAiScreen(courseId: widget.courseId, title: widget.title))),
          ),
        ),
      ]),
      body: AsyncView<List<dynamic>>(
        load: () async => await s.api.get('/api/courses/${widget.courseId}/students?details=true') as List<dynamic>,
        builder: (context, items, reload) {
          var list = items.where((x) => _q.isEmpty || '${x['full_name']} ${x['code'] ?? ''}'.contains(_q)).toList();
          if (_sort == 'absence') {
            list.sort((a, b) => ((b['absence_percent'] ?? 0) as num).compareTo((a['absence_percent'] ?? 0) as num));
          } else if (_sort == 'work') {
            list.sort((a, b) => ((a['submitted'] ?? 0) as num).compareTo((b['submitted'] ?? 0) as num));
          }
          return ListView(padding: const EdgeInsets.all(12), children: [
            TextField(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'بحث بالاسم أو رقم القيد'),
              onChanged: (v) => setState(() => _q = v.trim()),
            ),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'name', label: Text('الاسم')),
                ButtonSegment(value: 'absence', label: Text('الأكثر غياباً')),
                ButtonSegment(value: 'work', label: Text('الأقل تسليماً')),
              ],
              selected: {_sort},
              onSelectionChanged: (v) => setState(() => _sort = v.first),
            ),
            const SizedBox(height: 8),
            Text('${items.length} طالب', style: const TextStyle(color: Colors.grey)),
            if (list.isEmpty) const EmptyView('لا يوجد طلبة'),
            for (final x in list)
              Card(
                child: ListTile(
                  title: Text('${x['full_name']}'),
                  subtitle: Text([
                    if (x['code'] != null) '${x['code']}',
                    'غياب ${_pct(x['absence_percent'])} (${x['absent'] ?? 0} من ${x['sessions'] ?? 0})',
                    'سلّم ${x['submitted'] ?? 0} من ${x['assignments'] ?? 0} مهام',
                  ].join(' · ')),
                  trailing: ((x['absence_percent'] ?? 0) as num) >= 25
                      ? const StatusChip(StatusStyle('غياب مرتفع', AppColors.danger))
                      : ((x['absence_percent'] ?? 0) as num) >= 15
                          ? const StatusChip(StatusStyle('إنذار', AppColors.warning))
                          : const Icon(Icons.chevron_left),
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => StudentDetailScreen(id: x['id'] as int, name: '${x['full_name']}'))),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

// --------------------------------------------------------------------------- staff and faculty files

/// The staff (section "staff") or teaching staff ("faculty") of one's scope, each with their file.
class PersonnelScreen extends StatefulWidget {
  const PersonnelScreen({super.key, required this.section});
  final String section;

  @override
  State<PersonnelScreen> createState() => _PersonnelScreenState();
}

class _PersonnelScreenState extends State<PersonnelScreen> {
  final _q = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<Session>();
    final faculty = widget.section == 'faculty';
    return Scaffold(
      appBar: AppBar(title: Text(faculty ? 'أعضاء هيئة التدريس' : 'الموظفون')),
      body: AsyncView<Map<String, dynamic>>(
        key: ValueKey(_query),
        load: () async => await s.api.get(
            '/api/personnel?section=${widget.section}&limit=500&q=${Uri.encodeQueryComponent(_query)}') as Map<String, dynamic>,
        builder: (context, data, reload) {
          final items = data['items'] as List<dynamic>;
          return ListView(padding: const EdgeInsets.all(12), children: [
            TextField(
              controller: _q,
              textInputAction: TextInputAction.search,
              onSubmitted: (v) => setState(() => _query = v.trim()),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'بحث بالاسم أو الرقم أو الهاتف',
                suffixIcon: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => setState(() => _query = _q.text.trim())),
              ),
            ),
            const SizedBox(height: 8),
            Text('${data['total']} ${faculty ? 'عضو' : 'موظف'}', style: const TextStyle(color: Colors.grey)),
            if (items.isEmpty) const EmptyView('لا توجد نتائج'),
            for (final p in items)
              Card(
                child: ListTile(
                  leading: CircleAvatar(child: Text('${p['full_name']}'.characters.first)),
                  title: Text('${p['full_name']}'),
                  subtitle: Text([
                    if (p['title'] != null && '${p['title']}'.isNotEmpty) '${p['title']}' else roleLabels[p['role']] ?? '',
                    if (p['faculty'] != null) '${p['faculty']}',
                    if ((p['documents'] ?? 0) > 0) '${p['documents']} مستند',
                  ].join(' · ')),
                  trailing: p['is_active'] == false
                      ? const StatusChip(StatusStyle('موقوف', Colors.grey))
                      : p['status'] != 'active'
                          ? StatusChip(StatusStyle(_statusLabel('${p['status']}'), AppColors.warning))
                          : const Icon(Icons.chevron_left),
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => PersonnelDetailScreen(id: p['id'] as int, name: '${p['full_name']}'))),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

String _statusLabel(String s) =>
    const {'active': 'على رأس العمل', 'leave': 'إجازة', 'suspended': 'موقوف', 'retired': 'متقاعد', 'resigned': 'مستقيل'}[s] ?? s;

class PersonnelDetailScreen extends StatelessWidget {
  const PersonnelDetailScreen({super.key, required this.id, required this.name});
  final int id;
  final String name;

  @override
  Widget build(BuildContext context) {
    final s = context.read<Session>();
    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: AsyncView<List<dynamic>>(
        load: () => Future.wait([s.api.get('/api/personnel/$id'), s.api.get('/api/personnel/meta')]),
        builder: (context, data, reload) {
          final f = data[0] as Map<String, dynamic>;
          final meta = data[1] as Map<String, dynamic>;
          final p = f['person'] as Map<String, dynamic>;
          final rec = f['record'] as Map<String, dynamic>;
          final fields = ((meta['sections'] as Map)[f['section']]?['fields'] as List?) ?? [];
          final choices = (meta['choices'] as Map?) ?? {};
          String value(Map field) {
            final v = rec[field['key']];
            if (v == null || '$v'.isEmpty) return '';
            final c = choices[field['key']];
            return c is Map && c[v] != null ? '${c[v]}' : '$v';
          }

          final shown = [for (final fd in fields) if (value(fd as Map).isNotEmpty) fd];
          final docs = f['documents'] as List<dynamic>;
          final teaching = f['teaching'] as List<dynamic>;
          return ListView(padding: const EdgeInsets.all(12), children: [
            Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text('${p['full_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text([
                  roleLabels[p['role']] ?? '',
                  if (p['code'] != null) '${p['code']}',
                  if (p['faculty'] != null) '${p['faculty']}',
                  if (p['department'] != null) 'قسم ${p['department']}',
                ].join(' · ')),
              ),
            ),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (p['phone'] != null)
                FilledButton.tonalIcon(
                    onPressed: () => _launch(context, 'tel:${p['phone']}'),
                    icon: const Icon(Icons.call_outlined),
                    label: Text('${p['phone']}', textDirection: TextDirection.ltr)),
              if (p['email'] != null)
                FilledButton.tonalIcon(
                    onPressed: () => _launch(context, 'mailto:${p['email']}'),
                    icon: const Icon(Icons.mail_outline),
                    label: const Text('بريد')),
            ]),
            SectionCard(
              title: 'الملف الوظيفي',
              child: shown.isEmpty
                  ? const Text('لم تُدخل بيانات الملف بعد (تُدخل من لوحة الويب)')
                  : Column(children: [
                      for (final fd in shown)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            SizedBox(width: 130, child: Text('${fd['label']}', style: const TextStyle(color: Colors.grey))),
                            Expanded(child: Text(value(fd))),
                          ]),
                        ),
                      if (rec['national_id'] != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(children: [
                            const SizedBox(width: 130, child: Text('الرقم الوطني', style: TextStyle(color: Colors.grey))),
                            Text('${rec['national_id']}', textDirection: TextDirection.ltr),
                          ]),
                        ),
                    ]),
            ),
            if (teaching.isNotEmpty)
              SectionCard(
                title: 'المقررات التي يدرّسها',
                child: Column(children: [
                  for (final c in teaching)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text('${c['code']} — ${c['title']}'),
                      subtitle: Text([if (c['term'] != null) '${c['term']}', '${c['credits']} وحدات'].join(' · ')),
                      trailing: c['current'] == true ? const StatusChip(StatusStyle('هذا الفصل', AppColors.success)) : null,
                    ),
                ]),
              ),
            SectionCard(
              title: 'المستندات (${docs.length})',
              child: docs.isEmpty
                  ? const Text('لا توجد مستندات')
                  : Column(children: [
                      for (final d in docs)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.description_outlined),
                          title: Text('${d['title'] ?? d['type_label']}'),
                          subtitle: Text('${d['type_label']} · ${fmtDate(d['created_at'], time: false)}'),
                          onTap: () => downloadAndOpen(context, s, '/api/personnel/documents/${d['id']}/file',
                              (d['file']?['name'] as String?) ?? 'document'),
                        ),
                    ]),
            ),
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('تعديل الملف ورفع المستندات من لوحة الويب.', style: TextStyle(color: Colors.grey, fontSize: 12)),
            ),
          ]);
        },
      ),
    );
  }
}

// --------------------------------------------------------------------------- attendance reports

class AttendanceReportScreen extends StatefulWidget {
  const AttendanceReportScreen({super.key});

  @override
  State<AttendanceReportScreen> createState() => _AttendanceReportScreenState();
}

class _AttendanceReportScreenState extends State<AttendanceReportScreen> {
  String _period = 'week';
  int? _course;
  List<dynamic> _courses = [];

  @override
  void initState() {
    super.initState();
    context.read<Session>().api.get('/api/courses').then((c) {
      if (mounted) setState(() => _courses = c as List<dynamic>);
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<Session>();
    final qs = 'period=$_period&days=90${_course != null ? '&course_id=$_course' : ''}';
    return Scaffold(
      appBar: AppBar(title: const Text('تقرير الحضور'), actions: [
        if (!s.isInstructor)
          IfStaffAi(
            child: IconButton(
              icon: const Icon(Icons.policy_outlined),
              tooltip: 'أنماط غير معتادة',
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const AiReadingScreen(kind: 'patterns'))),
            ),
          ),
      ]),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        DropdownButtonFormField<int?>(
          initialValue: _course,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'المقرر'),
          items: [
            const DropdownMenuItem(value: null, child: Text('كل المقررات')),
            for (final c in _courses) DropdownMenuItem(value: c['id'] as int, child: Text('${c['code']} — ${c['title']}')),
          ],
          onChanged: (v) => setState(() => _course = v),
        ),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'day', label: Text('يومي')),
            ButtonSegment(value: 'week', label: Text('أسبوعي')),
            ButtonSegment(value: 'month', label: Text('شهري')),
          ],
          selected: {_period},
          onSelectionChanged: (v) => setState(() => _period = v.first),
        ),
        const SizedBox(height: 8),
        AsyncView<List<dynamic>>(
          key: ValueKey(qs),
          load: () async => await s.api.get('/api/reports/attendance?$qs') as List<dynamic>,
          builder: (context, rows, _) => rows.isEmpty
              ? const EmptyView('لا توجد جلسات حضور في هذه الفترة')
              : Column(children: [
                  for (final r in rows.reversed)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Row(children: [
                            Expanded(child: Text('${r['period']}', textDirection: TextDirection.ltr, textAlign: TextAlign.right)),
                            Text(_pct(r['rate']), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                          ]),
                          const SizedBox(height: 6),
                          LinearProgressIndicator(value: ((r['rate'] ?? 0) as num) / 100, minHeight: 8,
                              borderRadius: BorderRadius.circular(4)),
                          const SizedBox(height: 6),
                          Text('حضور ${r['present']} · تأخير ${r['late']} · غياب ${r['absent']} · بعذر ${r['excused']} · مراجعة ${r['pending']}',
                              style: const TextStyle(fontSize: 12, color: Colors.grey)),
                        ]),
                      ),
                    ),
                ]),
        ),
      ]),
    );
  }
}

/// Staff attendance: the last 30 days per employee, and each entrance QR's movements for a day.
class StaffAttendanceScreen extends StatelessWidget {
  const StaffAttendanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('دوام الموظفين'),
          bottom: const TabBar(tabs: [Tab(text: 'حركة اليوم'), Tab(text: 'آخر 30 يوماً')]),
        ),
        body: const TabBarView(children: [_DayMovement(), _StaffSummary()]),
      ),
    );
  }
}

class _StaffSummary extends StatelessWidget {
  const _StaffSummary();

  @override
  Widget build(BuildContext context) {
    final s = context.read<Session>();
    return AsyncView<List<dynamic>>(
      load: () async => await s.api.get('/api/reports/staff-attendance?days=30') as List<dynamic>,
      builder: (context, rows, _) => rows.isEmpty
          ? const EmptyView('لا توجد سجلات دوام')
          : ListView(padding: const EdgeInsets.all(12), children: [
              for (final r in rows)
                Card(
                  child: ListTile(
                    title: Text('${r['user']['full_name']}'),
                    subtitle: Text('${r['days']} يوم حضور · ${r['late']} تأخير · ${r['hours']} ساعة عمل'),
                    trailing: ((r['late'] ?? 0) as num) > 3 ? const StatusChip(StatusStyle('تأخير متكرر', AppColors.warning)) : null,
                  ),
                ),
            ]),
    );
  }
}

class _DayMovement extends StatefulWidget {
  const _DayMovement();

  @override
  State<_DayMovement> createState() => _DayMovementState();
}

class _DayMovementState extends State<_DayMovement> {
  int? _cp;
  DateTime _day = DateTime.now();

  String get _dayStr =>
      '${_day.year}-${_day.month.toString().padLeft(2, '0')}-${_day.day.toString().padLeft(2, '0')}';

  String _time(Object? v) {
    if (v == null) return '—';
    final d = DateTime.tryParse('$v')?.toLocal();
    return d == null ? '—' : '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<Session>();
    return AsyncView<List<dynamic>>(
      load: () async => await s.api.get('/api/attendance/checkpoints') as List<dynamic>,
      builder: (context, cps, _) {
        if (cps.isEmpty) {
          return const EmptyView('لا توجد نقاط دوام ثابتة. أنشئها واطبع رمزها من لوحة الويب: الحضور ← دوام الموظفين.');
        }
        final cp = _cp ?? cps.first['id'] as int;
        return ListView(padding: const EdgeInsets.all(12), children: [
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                initialValue: cp,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'نقطة الدوام'),
                items: [for (final c in cps) DropdownMenuItem(value: c['id'] as int, child: Text('${c['name']}'))],
                onChanged: (v) => setState(() => _cp = v),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today, size: 18),
              label: Text(_dayStr, textDirection: TextDirection.ltr),
              onPressed: () async {
                final d = await showDatePicker(
                    context: context, initialDate: _day, firstDate: DateTime(2024), lastDate: DateTime.now());
                if (d != null) setState(() => _day = d);
              },
            ),
          ]),
          const SizedBox(height: 8),
          AsyncView<Map<String, dynamic>>(
            key: ValueKey('$cp/$_dayStr'),
            load: () async => await s.api.get('/api/attendance/checkpoints/$cp/scans?day=$_dayStr') as Map<String, dynamic>,
            builder: (context, d, _) {
              final people = d['people'] as List<dynamic>;
              if (people.isEmpty) return const EmptyView('لا توجد مسحات في هذا اليوم');
              return Column(children: [
                Text('${people.length} موظف سجّل في هذا اليوم', style: const TextStyle(color: Colors.grey)),
                for (final p in people)
                  Card(
                    child: ListTile(
                      title: Text('${p['name']}'),
                      subtitle: Text('دخول ${_time(p['first_in'])} · خروج ${_time(p['last_out'])}\n'
                          '${(p['scans'] as List).map((x) => '${x['kind'] == 'in' ? 'دخول' : 'خروج'} ${_time(x['at'])}').join(' · ')}'),
                      isThreeLine: true,
                      trailing: p['status'] == null ? null : StatusChip.of(attendanceStatus, p['status'] as String?),
                    ),
                  ),
              ]);
            },
          ),
        ]);
      },
    );
  }
}
