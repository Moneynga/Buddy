import 'package:flutter/material.dart';
import '../api.dart';
import '../main.dart';

class ReviewQueue extends StatefulWidget {
  const ReviewQueue({super.key});
  @override
  State<ReviewQueue> createState() => _ReviewState();
}

class _ReviewState extends State<ReviewQueue> {
  Map queue = {'ids': [], 'listings': []};

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() => attempt(context, () async {
        final r = await api('/admin/queue');
        if (mounted) setState(() => queue = r);
      });

  Widget buttons(String path) => OverflowBar(children: [
        for (final a in ['approve', 'reject'])
          TextButton(
              onPressed: () => attempt(context, () async { await api('$path/$a', method: 'POST'); await load(); }),
              child: Text(a == 'approve' ? 'Approve' : 'Reject')),
      ]);

  Widget photos(List urls) => SizedBox(
        height: 160,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final u in urls)
            Padding(padding: const EdgeInsets.all(4),
                child: Image.network('$base$u', headers: {'Authorization': 'Bearer $token'})),
        ]),
      );

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(12), children: [
        for (final v in queue['ids']) ...[
          ListTile(title: Text('ID check: ${v['username']}')),
          photos(['/admin/verification/${v['id']}/selfie', '/admin/verification/${v['id']}/nrc']),
          buttons('/admin/verification/${v['id']}'),
          const Divider(),
        ],
        for (final l in queue['listings']) ...[
          ListTile(
              title: Text('${l['name']}, K${l['price']}'),
              subtitle: Text([l['status'], ...l['flags'], ...l['reports']].join('. '))),
          photos(l['photos']),
          buttons('/admin/listings/${l['id']}'),
          const Divider(),
        ],
      ]);
}
