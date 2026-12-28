import 'package:flutter/material.dart';
import '../api.dart';
import '../main.dart';
import '../widgets.dart';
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
          void actions(Map l) => showModalBottomSheet(
                context: context,
                builder: (sheet) {
                  Widget act(String label, Future<void> Function() f) => ListTile(title: Text(label), onTap: () {
                        Navigator.pop(sheet);
                        attempt(context, () async { await f(); reload(); });
                      });
                  Future<void> status(String v) async => await api('/listings/${l['id']}/status/$v', method: 'PATCH');
                  return SafeArea(child: ListView(shrinkWrap: true, children: [
                    ListTile(title: Text('${l['name']}, K${l['price']}'), subtitle: Text('${l['description']}\n${l['status']}')),
                    if (mine) ...[
                      act('Mark sold', () => status('sold')),
                      act('Mark available', () => status('available')),
                      act('Boost', () => boostDialog(context, l['id'])),
                      act('Delete', () => status('deleted')),
                    ] else ...[
                      act('Ask if it’s still available', () async => await api('/chats/${widget.id}', method: 'POST', body: {'text': 'Is ${l['name']} still available?'})),
                      act('Report listing', () => reportDialog(context, 'listing', l['id'])),
                      if (l['status'] == 'sold')
                        for (var n = 5; n > 0; n--) act('Rate $n of 5', () async => await api('/listings/${l['id']}/review', method: 'POST', body: {'stars': n})),
                    ],
                  ]));
                },
              );
          return Scaffold(
            appBar: AppBar(title: const Text('Shop')),
            body: ListView(padding: const EdgeInsets.all(14), children: [
              Center(child: avatar(widget.id, s['username'], picture: s['picture'], r: 48)),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(s['username'], style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                if (s['verified']) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.verified, color: Colors.blue)),
              ]),
              Text('${s['location']}. ${s['followers']} followers, ${s['sales']} good sales', textAlign: TextAlign.center),
              const SizedBox(height: 10),
              if (!mine) ...[
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  FilledButton(
                    onPressed: () => attempt(context, () async { await api('/shops/${widget.id}/follow', method: 'POST'); reload(); }),
                    child: Text(s['following'] ? 'Following' : 'Follow'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: charcoal, foregroundColor: Colors.white),
                    onPressed: () => open(context, ChatScreen(widget.id, s['username'])),
                    child: const Text('Message seller'),
                  ),
                ]),
                const Padding(padding: EdgeInsets.all(10), child: Text('Inspect the item before you pay. Never send money in advance to an unverified seller.', textAlign: TextAlign.center)),
                TextButton(onPressed: () => reportDialog(context, 'user', widget.id), child: const Text('Report seller')),
              ],
              const Text('All products', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 14, crossAxisSpacing: 14, childAspectRatio: .75, children: [
                for (final l in s['listings'])
                  InkWell(
                    onTap: () => actions(l),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: l['photo'] == null
                            ? const Center(child: Icon(Icons.shopping_bag, size: 56))
                            : Image.network('$base${l['photo']}', width: double.infinity, fit: BoxFit.cover),
                      )),
                      Text('K${l['price']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text('${l['name']}${l['status'] == 'available' ? '' : ' (${l['status']})'}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
              ]),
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
