import 'package:flutter/material.dart';
import '../api.dart';
import '../main.dart';
import '../sample_data.dart';
import '../widgets.dart';
import 'chat.dart';
import 'product.dart';

class ShopScreen extends StatefulWidget {
  const ShopScreen(this.id, {super.key});
  final int id;
  @override
  State<ShopScreen> createState() => _ShopState();
}

class _ShopState extends State<ShopScreen> {
  late Future<Map<String, dynamic>> data = _fetchShop();
  bool _localFollowing = false;

  Future<Map<String, dynamic>> _fetchShop() async {
    try {
      final res = await api('/shops/${widget.id}');
      return Map<String, dynamic>.from(res);
    } catch (_) {
      // Sample fallback for preview/offline shop IDs
      final shop = SampleData.shops.firstWhere(
        (s) => s['id'] == widget.id,
        orElse: () => SampleData.shops.first,
      );
      final listings = SampleData.listings.where((l) => l['seller_id'] == shop['id']).toList();
      return {
        ...shop,
        'following': _localFollowing,
        'listings': listings,
      };
    }
  }

  void reload() => setState(() => data = _fetchShop());

  Future<void> _rateSeller(BuildContext context, Map<String, dynamic> shop) async {
    int selected = 5;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setLocal) => AlertDialog(
          title: Text('Rate ${shop['username']}'),
          content: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              5,
              (i) => IconButton(
                icon: Icon(i < selected ? Icons.star : Icons.star_border, color: yellow, size: 32),
                onPressed: () => setLocal(() => selected = i + 1),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Submit rating')),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      final listings = (shop['listings'] as List?) ?? [];
      if (listings.isNotEmpty) {
        try {
          await api('/listings/${listings.first['id']}/review', method: 'POST', body: {'stars': selected});
        } catch (_) {}
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Rated ${shop['username']} $selected/5 stars')));
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: data,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return Scaffold(appBar: AppBar(title: const Text('Shop')), body: const BuddyLoadingState(message: 'Loading shop...'));
          }
          if (snap.hasError || !snap.hasData) {
            return Scaffold(
              appBar: AppBar(title: const Text('Shop')),
              body: BuddyErrorState(message: '${snap.error ?? 'Could not load shop'}', onRetry: reload),
            );
          }

          final s = snap.data!;
          final mine = user != null && s['id'] == user!['id'];
          final listings = List<Map<String, dynamic>>.from(s['listings'] ?? []);

          void sellerActions(Map<String, dynamic> l) => showModalBottomSheet(
                context: context,
                builder: (sheet) {
                  Widget act(String label, IconData icon, Future<void> Function() f) => ListTile(
                        leading: Icon(icon),
                        title: Text(label),
                        onTap: () {
                          Navigator.pop(sheet);
                          attempt(context, () async {
                            await f();
                            reload();
                          });
                        },
                      );
                  Future<void> status(String v) async => await api('/listings/${l['id']}/status/$v', method: 'PATCH');
                  return SafeArea(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        ListTile(
                          title: Text('${l['name']} • K${l['price']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text('Status: ${l['status']}'),
                        ),
                        if (mine) ...[
                          act('View product page', Icons.open_in_new, () async => open(context, ProductScreen(l))),
                          act('Mark sold', Icons.check_circle_outline, () => status('sold')),
                          act('Mark available', Icons.refresh, () => status('available')),
                          act('Boost listing', Icons.bolt, () => boostDialog(context, l['id'])),
                          act('Delete listing', Icons.delete_outline, () => _confirmDelete(context, () => status('deleted'))),
                        ] else ...[
                          act('Ask if it’s still available', Icons.chat_bubble_outline, () async {
                            await api('/chats/${widget.id}', method: 'POST', body: {'text': 'Is ${l['name']} still available?'});
                          }),
                          act('Report listing', Icons.flag_outlined, () => reportDialog(context, 'listing', l['id'])),
                        ],
                      ],
                    ),
                  );
                },
              );

          return Scaffold(
            appBar: AppBar(
              title: Text(s['username']),
              actions: [
                if (!mine)
                  IconButton(
                    tooltip: 'Report seller',
                    icon: const Icon(Icons.flag_outlined),
                    onPressed: () => reportDialog(context, 'user', widget.id),
                  ),
              ],
            ),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(child: avatar(widget.id, s['username'], picture: s['picture'], r: 46)),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(s['username'], style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                    if (s['verified'] == true)
                      const Padding(
                        padding: EdgeInsets.only(left: 6),
                        child: Icon(Icons.verified, color: Colors.blue),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${s['location']} • ${s['followers'] ?? 0} followers • ${s['sales'] ?? 0} good sales',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 14),
                if (!mine) ...[
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: () async {
                            try {
                              await api('/shops/${widget.id}/follow', method: 'POST');
                            } catch (_) {
                              _localFollowing = !_localFollowing;
                            }
                            reload();
                          },
                          child: Text((s['following'] == true || _localFollowing) ? 'Following' : 'Follow'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => open(context, ChatScreen(widget.id, s['username'])),
                          child: const Text('Message'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      IconButton.outlined(
                        tooltip: 'Rate seller',
                        onPressed: () => _rateSeller(context, s),
                        icon: const Icon(Icons.star_outline, color: yellow),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: softDark, borderRadius: BorderRadius.circular(14)),
                    child: const Text(
                      'Inspect the item before you pay. Never send money in advance to an unverified seller.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Colors.white70),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Text('Products (${listings.length})', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                if (listings.isEmpty)
                  const BuddyEmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'No products yet',
                    subtitle: 'Check back soon for new listings from this shop.',
                  )
                else
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    childAspectRatio: .75,
                    children: [
                      for (final l in listings)
                        InkWell(
                          onTap: () => mine
                              ? sellerActions(l)
                              : open(
                                  context,
                                  ProductScreen({
                                    ...l,
                                    'seller_id': s['id'],
                                    'seller': s['username'],
                                    'area': s['location'],
                                    'verified': s['verified'],
                                    'picture': s['picture'],
                                  }),
                                ),
                          onLongPress: () => sellerActions(l),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(20),
                                  child: Container(
                                    width: double.infinity,
                                    color: softDark,
                                    child: l['photo'] == null
                                        ? const Center(child: Icon(Icons.shopping_bag, size: 48, color: yellow))
                                        : Image.network('$base${l['photo']}', width: double.infinity, fit: BoxFit.cover),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text('K${l['price']}', style: const TextStyle(fontWeight: FontWeight.w800, color: yellow)),
                              Text(
                                '${l['name']}${l['status'] == 'available' ? '' : ' (${l['status']})'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          );
        },
      );
}

Future<void> _confirmDelete(BuildContext context, Future<void> Function() onConfirm) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Delete listing?'),
      content: const Text('This listing will be removed from your shop and search.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
          onPressed: () => Navigator.pop(c, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (ok == true) await onConfirm();
}

Future<void> boostDialog(BuildContext context, int id) async {
  final ref = TextEditingController();
  int selectedDays = 7;
  final prices = {3: 50, 7: 100, 14: 180};

  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setLocal) => AlertDialog(
        title: const Text('Boost listing'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Choose a boost package:', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final days in prices.keys)
                  ChoiceChip(
                    label: Text('$days days • K${prices[days]}'),
                    selected: selectedDays == days,
                    selectedColor: yellow,
                    labelStyle: TextStyle(color: selectedDays == days ? charcoal : Colors.white),
                    onSelected: (_) => setLocal(() => selectedDays = days),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Pay via MTN MoMo (0960 000 000) or Airtel Money (0970 000 000), then enter your transaction ID below.',
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
            const SizedBox(height: 10),
            TextField(controller: ref, decoration: const InputDecoration(labelText: 'Transaction ID')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Send for approval')),
        ],
      ),
    ),
  );
  if (ok == true) {
    await api('/boosts', method: 'POST', body: {
      'listing_id': id,
      'amount': prices[selectedDays],
      'reference': ref.text.trim(),
    });
  }
}

Future<void> reportDialog(BuildContext context, String kind, int id) async {
  final why = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Report'),
      content: TextField(controller: why, decoration: const InputDecoration(labelText: 'What is wrong?')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Send report')),
      ],
    ),
  );
  if (ok == true && context.mounted) {
    await attempt(context, () => api('/reports', method: 'POST', body: {'kind': kind, 'target': id, 'reason': why.text.trim()}));
  }
}
