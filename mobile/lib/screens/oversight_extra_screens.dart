import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../links.dart';
import '../state/session.dart';
import '../widgets/common.dart';

/// Message oversight (messages.oversight, university-wide): read any conversation; each reading is
/// written to the audit log by the server.
class OversightScreen extends StatefulWidget {
  const OversightScreen({super.key});

  @override
  State<OversightScreen> createState() => _OversightScreenState();
}

class _OversightScreenState extends State<OversightScreen> {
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
    return Scaffold(
      appBar: AppBar(title: const Text('رقابة الرسائل')),
      body: AsyncView<Map<String, dynamic>>(
        key: ValueKey(_query),
        load: () async =>
            await s.api.get('/api/oversight/conversations?limit=100&q=${Uri.encodeQueryComponent(_query)}') as Map<String, dynamic>,
        builder: (context, data, _) {
          final items = data['items'] as List<dynamic>;
          return ListView(padding: const EdgeInsets.all(12), children: [
            TextField(
              controller: _q,
              textInputAction: TextInputAction.search,
              onSubmitted: (v) => setState(() => _query = v.trim()),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'بحث بالموضوع أو اسم مشارك'),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('كل اطلاع على محادثة يُسجَّل في سجل التدقيق.', style: TextStyle(fontSize: 12, color: Colors.grey)),
            ),
            if (items.isEmpty) const EmptyView('لا توجد محادثات'),
            for (final c in items)
              Card(
                child: ListTile(
                  title: Text('${c['subject']}'),
                  subtitle: Text('${(c['participants'] as List).map((p) => p['full_name']).join('، ')}\n${c['last'] ?? ''}',
                      maxLines: 3, overflow: TextOverflow.ellipsis),
                  isThreeLine: true,
                  trailing: Text('${c['messages']}', style: const TextStyle(color: Colors.grey)),
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => _OversightThread(id: c['id'] as int, subject: '${c['subject']}'))),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

class _OversightThread extends StatelessWidget {
  const _OversightThread({required this.id, required this.subject});
  final int id;
  final String subject;

  @override
  Widget build(BuildContext context) {
    final s = context.read<Session>();
    return Scaffold(
      appBar: AppBar(title: Text(subject)),
      body: AsyncView<Map<String, dynamic>>(
        load: () async => await s.api.get('/api/oversight/conversations/$id') as Map<String, dynamic>,
        builder: (context, c, _) => ListView(padding: const EdgeInsets.all(12), children: [
          Text('المشاركون: ${(c['participants'] as List).map((p) => p['full_name']).join('، ')}',
              style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 8),
          for (final m in c['messages'] as List)
            Card(
              color: m['hidden'] == true ? AppColors.danger.withValues(alpha: 0.06) : null,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${m['sender'] ?? '—'} · ${fmtDate(m['created_at'])}${m['hidden'] == true ? ' · مخفية' : ''}',
                      style: const TextStyle(fontSize: 12, color: Colors.grey)),
                  if ('${m['body'] ?? ''}'.isNotEmpty) Text('${m['body']}'),
                  for (final f in (m['files'] as List? ?? []))
                    TextButton.icon(
                      icon: const Icon(Icons.attach_file, size: 18),
                      label: Text('${f['name']}'),
                      onPressed: () => downloadAndOpen(context, s, '/api/files/${f['id']}', '${f['name']}'),
                    ),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Requests to delete accounts for good: the ones this account files or may decide.
class DeletionsScreen extends StatefulWidget {
  const DeletionsScreen({super.key});

  @override
  State<DeletionsScreen> createState() => _DeletionsScreenState();
}

class _DeletionsScreenState extends State<DeletionsScreen> {
  int _v = 0;

  Future<void> _decide(Map r, bool approve) async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(approve ? 'حذف الحساب نهائياً؟' : 'رفض الطلب'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(approve ? 'سيُحذف حساب ${r['target']['full_name']} وكل بياناته، ولا يمكن التراجع.' : 'سيصل الرفض لمقدم الطلب.'),
          TextField(controller: note, decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')),
          FilledButton(
            style: approve ? FilledButton.styleFrom(backgroundColor: AppColors.danger, foregroundColor: Colors.white) : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(approve ? 'حذف نهائي' : 'رفض'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await context.read<Session>().api.post('/api/account-deletions/${r['id']}', {'approve': approve, 'note': note.text.trim()});
      if (mounted) setState(() => _v++);
    } catch (e) {
      if (mounted) showMessage(context, e, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<Session>();
    const labels = {'pending': 'قيد النظر', 'approved': 'حُذف', 'rejected': 'مرفوض'};
    const colors = {'pending': AppColors.warning, 'approved': AppColors.danger, 'rejected': Colors.grey};
    return Scaffold(
      appBar: AppBar(title: const Text('طلبات حذف الحسابات')),
      body: AsyncView<List<dynamic>>(
        key: ValueKey(_v),
        load: () async => await s.api.get('/api/account-deletions') as List<dynamic>,
        builder: (context, items, _) => ListView(padding: const EdgeInsets.all(12), children: [
          if (items.isEmpty) const EmptyView('لا توجد طلبات'),
          for (final r in items)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(
                      child: Text('${r['target']['full_name']}${r['target']['code'] != null ? ' · ${r['target']['code']}' : ''}',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    StatusChip(StatusStyle(labels[r['status']] ?? '${r['status']}', colors[r['status']] ?? Colors.grey)),
                  ]),
                  Text('${roleLabels[r['target']['role']] ?? ''} · طلبه ${r['requested_by'] ?? '—'} · ${fmtDate(r['created_at'])}',
                      style: const TextStyle(fontSize: 12, color: Colors.grey)),
                  const SizedBox(height: 4),
                  Text('${r['reason']}'),
                  if (r['decision_note'] != null && '${r['decision_note']}'.isNotEmpty)
                    Text('القرار: ${r['decision_note']} (${r['decided_by'] ?? ''})', style: const TextStyle(fontSize: 12)),
                  if (r['can_decide'] == true)
                    OverflowBar(alignment: MainAxisAlignment.end, children: [
                      TextButton(onPressed: () => _decide(r as Map, false), child: const Text('رفض')),
                      FilledButton.tonal(onPressed: () => _decide(r as Map, true), child: const Text('حذف نهائي')),
                    ]),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}
