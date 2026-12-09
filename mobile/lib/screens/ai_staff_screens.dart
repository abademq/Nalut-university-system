import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../state/session.dart';
import '../widgets/common.dart';

/// Whether the AI tools for staff are on for this account (asked once per app run).
bool? _staffAi;

Future<bool> staffAiAvailable(Session s) async {
  if (_staffAi != null) return _staffAi!;
  try {
    final r = await s.api.get('/api/ai/status') as Map<String, dynamic>;
    _staffAi = r['staff'] == true;
  } catch (_) {
    return false;
  }
  return _staffAi!;
}

/// Shows [child] only when the staff AI tools are available.
class IfStaffAi extends StatelessWidget {
  const IfStaffAi({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
        future: staffAiAvailable(context.read<Session>()),
        builder: (context, snap) => snap.data == true ? child : const SizedBox.shrink(),
      );
}

const _aiNote = 'اقتراح من الذكاء الاصطناعي: راجعه قبل اعتماده.';

Widget _bullets(List<dynamic> items) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final x in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('•  '),
            Expanded(child: Text('$x')),
          ]),
        ),
    ]);

/// The teacher's AI help for one course: where the class stands, and practice questions.
class CourseAiScreen extends StatelessWidget {
  const CourseAiScreen({super.key, required this.courseId, required this.title});
  final int courseId;
  final String title;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text('تحليل ذكي — $title'),
          bottom: const TabBar(tabs: [Tab(text: 'وضع الصف'), Tab(text: 'أسئلة مراجعة')]),
        ),
        body: TabBarView(children: [_Summary(courseId: courseId), _Questions(courseId: courseId)]),
      ),
    );
  }
}

class _Summary extends StatefulWidget {
  const _Summary({required this.courseId});
  final int courseId;

  @override
  State<_Summary> createState() => _SummaryState();
}

class _SummaryState extends State<_Summary> {
  int _v = 0;
  bool _fresh = false;

  @override
  Widget build(BuildContext context) {
    final s = context.read<Session>();
    return AsyncView<Map<String, dynamic>>(
      key: ValueKey(_v),
      load: () async =>
          await s.api.post('/api/ai/courses/${widget.courseId}/summary${_fresh ? '?fresh=true' : ''}') as Map<String, dynamic>,
      builder: (context, r, _) => ListView(padding: const EdgeInsets.all(12), children: [
        SectionCard(title: 'نظرة عامة', child: Text('${r['overview'] ?? ''}')),
        if ((r['at_risk'] as List?)?.isNotEmpty == true)
          SectionCard(
            title: 'يحتاجون اهتماماً',
            child: Column(children: [
              for (final x in r['at_risk'] as List)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.person_search_outlined, color: AppColors.warning),
                  title: Text('${x['student']}'),
                  subtitle: Text('${x['reason']}\nالمقترح: ${x['suggestion']}'),
                  isThreeLine: true,
                ),
            ]),
          ),
        if ((r['difficult_parts'] as List?)?.isNotEmpty == true)
          SectionCard(title: 'الأجزاء الأصعب', child: _bullets(r['difficult_parts'] as List)),
        if ((r['suggestions'] as List?)?.isNotEmpty == true)
          SectionCard(title: 'اقتراحات', child: _bullets(r['suggestions'] as List)),
        Text('$_aiNote ${r['cached'] == true ? '(محفوظ ${fmtRelative(r['generated_at'], past: true)})' : ''}',
            style: const TextStyle(fontSize: 12, color: Colors.grey)),
        TextButton.icon(
          icon: const Icon(Icons.refresh),
          label: const Text('تحليل جديد'),
          onPressed: () => setState(() {
            _fresh = true;
            _v++;
          }),
        ),
      ]),
    );
  }
}

class _Questions extends StatefulWidget {
  const _Questions({required this.courseId});
  final int courseId;

  @override
  State<_Questions> createState() => _QuestionsState();
}

class _QuestionsState extends State<_Questions> {
  final _topic = TextEditingController();
  String _kind = 'mixed';
  String _level = 'medium';
  int _count = 5;
  bool _busy = false;
  List<dynamic> _items = [];

  @override
  void dispose() {
    _topic.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (_topic.text.trim().length < 3) return showMessage(context, 'اكتب الموضوع', error: true);
    setState(() => _busy = true);
    try {
      final r = await context.read<Session>().api.post('/api/ai/courses/${widget.courseId}/questions',
          {'topic': _topic.text.trim(), 'count': _count, 'kind': _kind, 'level': _level}) as Map<String, dynamic>;
      if (mounted) setState(() => _items = r['questions'] as List<dynamic>);
    } catch (e) {
      if (mounted) showMessage(context, e, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(12), children: [
      TextField(controller: _topic, decoration: const InputDecoration(labelText: 'الموضوع', hintText: 'مثال: الحلقات التكرارية')),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            initialValue: _kind,
            decoration: const InputDecoration(labelText: 'النوع'),
            items: const [
              DropdownMenuItem(value: 'mixed', child: Text('منوّعة')),
              DropdownMenuItem(value: 'mcq', child: Text('اختيار من متعدد')),
              DropdownMenuItem(value: 'short', child: Text('إجابة قصيرة')),
            ],
            onChanged: (v) => setState(() => _kind = v!),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: DropdownButtonFormField<String>(
            initialValue: _level,
            decoration: const InputDecoration(labelText: 'المستوى'),
            items: const [
              DropdownMenuItem(value: 'easy', child: Text('سهل')),
              DropdownMenuItem(value: 'medium', child: Text('متوسط')),
              DropdownMenuItem(value: 'hard', child: Text('صعب')),
            ],
            onChanged: (v) => setState(() => _level = v!),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 80,
          child: DropdownButtonFormField<int>(
            initialValue: _count,
            decoration: const InputDecoration(labelText: 'العدد'),
            items: [for (final n in const [3, 5, 8, 10, 15]) DropdownMenuItem(value: n, child: Text('$n'))],
            onChanged: (v) => setState(() => _count = v!),
          ),
        ),
      ]),
      const SizedBox(height: 8),
      FilledButton.icon(
        onPressed: _busy ? null : _go,
        icon: const Icon(Icons.auto_awesome),
        label: Text(_busy ? 'جارٍ التوليد…' : 'توليد الأسئلة'),
      ),
      for (final (i, q) in _items.indexed)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${i + 1}. ${q['question']}', style: const TextStyle(fontWeight: FontWeight.bold)),
              for (final c in (q['choices'] as List? ?? [])) Text('   ◦ $c'),
              const SizedBox(height: 6),
              Text('الإجابة: ${q['answer']}', style: TextStyle(color: goldText(context))),
              if ('${q['explanation'] ?? ''}'.isNotEmpty)
                Text('${q['explanation']}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
            ]),
          ),
        ),
      if (_items.isNotEmpty) const Text(_aiNote, style: TextStyle(fontSize: 12, color: Colors.grey)),
    ]);
  }
}

/// A suggested feedback for a submission, put in the feedback field for the teacher to edit.
Future<String?> draftFeedback(BuildContext context, int submissionId) async {
  try {
    final r = await context.read<Session>().api.post('/api/ai/submissions/$submissionId/feedback-draft') as Map;
    return '${r['feedback'] ?? ''}';
  } catch (e) {
    if (context.mounted) showMessage(context, e, error: true);
    return null;
  }
}

/// A clearer wording of a notification (title, text); null on failure.
Future<Map<String, dynamic>?> composeNotification(BuildContext context, String draft, String purpose) async {
  try {
    return await context.read<Session>().api.post('/api/ai/compose', {
      'draft': draft,
      'purpose': const {'announcement', 'academic_note', 'official_warning', 'admin_notice'}.contains(purpose)
          ? purpose
          : 'announcement',
    }) as Map<String, dynamic>;
  } catch (e) {
    if (context.mounted) showMessage(context, e, error: true);
    return null;
  }
}

/// The administration's AI readings: the report in words, and unusual attendance patterns.
class AiReadingScreen extends StatelessWidget {
  const AiReadingScreen({super.key, required this.kind});
  final String kind; // narrative | patterns

  @override
  Widget build(BuildContext context) {
    final s = context.read<Session>();
    final narrative = kind == 'narrative';
    return Scaffold(
      appBar: AppBar(title: Text(narrative ? 'قراءة ذكية للتقرير' : 'أنماط الحضور غير المعتادة')),
      body: AsyncView<Map<String, dynamic>>(
        load: () async => await s.api.post(narrative ? '/api/ai/reports/narrative' : '/api/ai/attendance/patterns?days=30')
            as Map<String, dynamic>,
        builder: (context, r, _) => ListView(padding: const EdgeInsets.all(12), children: [
          if (narrative) ...[
            SectionCard(title: 'الخلاصة', child: Text('${r['headline'] ?? ''}')),
            SectionCard(title: 'ما تظهره الأرقام', child: _bullets(r['findings'] as List? ?? [])),
            SectionCard(title: 'توصيات', child: _bullets(r['recommendations'] as List? ?? [])),
          ] else ...[
            SectionCard(title: 'الملخص', child: Text('${r['summary'] ?? ''}')),
            for (final x in r['items'] as List? ?? [])
              Card(
                child: ListTile(
                  leading: const Icon(Icons.policy_outlined, color: AppColors.warning),
                  title: Text('${x['what']}'),
                  subtitle: Text('${x['why_it_matters']}\nللتحقق: ${x['what_to_check']}'),
                  isThreeLine: true,
                ),
              ),
            if (r['accounts'] is Map && (r['accounts'] as Map).isNotEmpty)
              SectionCard(
                title: 'الحسابات المذكورة',
                child: Text((r['accounts'] as Map).entries.map((e) => '${e.key}: ${e.value}').join('\n')),
              ),
          ],
          const Text('$_aiNote الأنماط مؤشرات للمراجعة وليست دليلاً على مخالفة.', style: TextStyle(fontSize: 12, color: Colors.grey)),
        ]),
      ),
    );
  }
}
