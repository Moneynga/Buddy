import 'package:flutter/material.dart';
import '../api.dart';
import '../main.dart';
import 'chat.dart';

class ShopScreen extends StatefulWidget {
  const ShopScreen(this.id, {super.key});
  final int id;
  @override
  State<ShopScreen> createState() => _ShopState();
}

class _ShopState extends State<ShopScreen> {
  late Future data = api('/shops/${widget.id}');
  void reload() => setState(() { data = api('/shops/${widget.id}'); });

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: data,
        builder: (context, snap) {
          if (!snap.hasData) return Scaffold(appBar: AppBar(), body: Center(child: Text(snap.hasError ? '${snap.error}' : 'Loading')));
          final s = snap.data;
          final mine = s['id'] == user!['id'];
          return Scaffold(
            appBar: AppBar(title: Text(s['username'])),
            body: ListView(children: [
              ListTile(title: Text(s['location']), subtitle: Text('${s['followers']} followers, ${s['sales']} good sales'
                  '${s['rating'] > 0 ? ', rated ${s['rating'].toStringAsFixed(1)}' : ''}'),
                  trailing: s['verified'] ? const Chip(avatar: Icon(Icons.verified), label: Text('Verified')) : null),
              if (!mine) const Padding(padding: EdgeInsets.all(12),
                  child: Text('Inspect the item before you pay. Never send money in advance to an unverified seller.')),
              if (!mine) TextButton(onPressed: () => reportDialog(context, 'user', widget.id), child: const Text('Report seller')),
              if (!mine)
                OverflowBar(children: [
                  FilledButton(
                    onPressed: () => attempt(context, () async { await api('/shops/${widget.id}/follow', method: 'POST'); reload(); }),
                    child: Text(s['following'] ? 'Following' : 'Follow'),
                  ),
                  TextButton(onPressed: () => open(context, ChatScreen(widget.id, s['username'])), child: const Text('Message seller')),
                ]),
              for (final l in s['listings'])
                ListTile(
                  leading: l['photo'] == null ? const Icon(Icons.shopping_bag) : Image.network('$base${l['photo']}', width: 56, fit: BoxFit.cover),
                  title: Text(l['name']),
                  subtitle: Text('K${l['price']}  ${l['status']}'),
                  trailing: mine
                      ? PopupMenuButton<String>(
                          onSelected: (v) => attempt(context, () async {
                            if (v == 'boost') {
                              await boostDialog(context, l['id']);
                            } else {
                              await api('/listings/${l['id']}/status/$v', method: 'PATCH');
                              reload();
                            }
                          }),
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'sold', child: Text('Mark sold')),
                            PopupMenuItem(value: 'available', child: Text('Mark available')),
                            PopupMenuItem(value: 'boost', child: Text('Boost')),
                            PopupMenuItem(value: 'deleted', child: Text('Delete')),
                          ],
                        )
                      : PopupMenuButton<String>(
                          onSelected: (v) => v == 'report'
                              ? reportDialog(context, 'listing', l['id'])
                              : attempt(context, () async {
                                  await api('/listings/${l['id']}/review', method: 'POST', body: {'stars': int.parse(v)});
                                  reload();
                                }),
                          itemBuilder: (_) => [
                            const PopupMenuItem(value: 'report', child: Text('Report listing')),
                            if (l['status'] == 'sold')
                              for (var n = 5; n > 0; n--) PopupMenuItem(value: '$n', child: Text('Rate $n of 5')),
                          ],
                        ),
                ),
            ]),
          );
        },
      );
}

Future<void> boostDialog(BuildContext context, int id) async {
  final amount = TextEditingController(), ref = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Boost for 7 days'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Pay by MoMo or Airtel Money, then enter the details.'),
        TextField(controller: amount, decoration: const InputDecoration(labelText: 'Amount paid (K)')),
        TextField(controller: ref, decoration: const InputDecoration(labelText: 'Transaction ID')),
      ]),
      actions: [FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Send for approval'))],
    ),
  );
  if (ok == true) await api('/boosts', method: 'POST', body: {'listing_id': id, 'amount': amount.text, 'reference': ref.text.trim()});
}

Future<void> reportDialog(BuildContext context, String kind, int id) async {
  final why = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Report'),
      content: TextField(controller: why, decoration: const InputDecoration(labelText: 'What is wrong?')),
      actions: [FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Send report'))],
    ),
  );
  if (ok == true && context.mounted) {
    await attempt(context, () => api('/reports', method: 'POST', body: {'kind': kind, 'target': id, 'reason': why.text.trim()}));
  }
}
