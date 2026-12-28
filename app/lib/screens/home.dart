import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../api.dart';
import '../location.dart';
import '../main.dart';
import '../sample_data.dart';
import '../widgets.dart';
import 'account.dart';
import 'clips.dart';
import 'inbox.dart';
import 'product.dart';
import 'sell.dart';
import 'shop.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeState();
}

class _HomeState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  List<Map<String, dynamic>> items = [];
  List<Map<String, dynamic>> shops = [];
  String q = '';
  String category = 'All';
  String searchTab = 'Products';
  int pick = 0;
  int tab = 0;
  int unread = 0;
  bool loading = true;
  String? error;
  final drag = <int, Offset>{};
  WebSocketChannel? ws;
  late final AnimationController _bobCtrl = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat();

  static const categories = ['All', 'Shoes', 'Phones', 'Clothes', 'Bags', 'Electronics', 'Accessories', 'Other'];

  @override
  void initState() {
    super.initState();
    locate().then((at) => api('/me/location', method: 'POST', body: at)).catchError((_) {}).whenComplete(load);
    count();
    try {
      ws = WebSocketChannel.connect(Uri.parse('${base.replaceFirst('http', 'ws')}/ws'));
      if (token != null) ws!.sink.add(token!);
      ws!.stream.listen((m) {
        final d = jsonDecode(m);
        if (d['type'] == 'notification' && mounted) {
          setState(() => unread++);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['text'])));
        }
      }, onError: (_) {});
    } catch (_) {}
  }

  @override
  void dispose() {
    _bobCtrl.dispose();
    ws?.sink.close();
    super.dispose();
  }

  Future<void> count() async {
    try {
      final List n = await api('/notifications');
      if (mounted) setState(() => unread = n.where((x) => x['read'] != true).length);
    } catch (_) {
      if (mounted) {
        setState(() => unread = SampleData.notifications.where((x) => x['read'] != true).length);
      }
    }
  }

  Future<void> load() async {
    if (mounted) setState(() { loading = true; error = null; });
    final asked = q;
    try {
      final r = await api('/listings?q=${Uri.encodeQueryComponent(asked)}');
      if (!mounted || asked != q) return;
      final list = List<Map<String, dynamic>>.from(r);
      if (list.isEmpty && asked.trim().isEmpty) {
        setState(() {
          items = List<Map<String, dynamic>>.from(SampleData.listings);
          shops = List<Map<String, dynamic>>.from(SampleData.shops);
          loading = false;
          pick = 0;
          drag.clear();
        });
      } else {
        setState(() {
          items = list;
          shops = _deriveShops(list);
          loading = false;
          pick = 0;
          drag.clear();
        });
      }
    } catch (_) {
      if (!mounted || asked != q) return;
      final ql = asked.trim().toLowerCase();
      final filtered = SampleData.listings
          .where((i) =>
              ql.isEmpty ||
              i['name'].toString().toLowerCase().contains(ql) ||
              i['category'].toString().toLowerCase().contains(ql) ||
              i['seller'].toString().toLowerCase().contains(ql))
          .toList();
      final filteredShops = SampleData.shops
          .where((s) =>
              ql.isEmpty ||
              s['username'].toString().toLowerCase().contains(ql) ||
              s['location'].toString().toLowerCase().contains(ql))
          .toList();
      setState(() {
        items = filtered;
        shops = filteredShops;
        loading = false;
        pick = 0;
        drag.clear();
      });
    }
  }

  List<Map<String, dynamic>> _deriveShops(List<Map<String, dynamic>> list) {
    final map = <int, Map<String, dynamic>>{};
    for (final i in list) {
      final sid = i['seller_id'] as int;
      map.putIfAbsent(
        sid,
        () => {
          'id': sid,
          'username': i['seller'],
          'location': i['area'],
          'verified': i['verified'] ?? false,
          'km': i['km'],
          'picture': i['picture'],
        },
      );
    }
    return map.values.toList();
  }

  List<Map<String, dynamic>> get _filteredItems =>
      items.where((i) => category == 'All' || i['category'] == category).toList();

  Widget search() => Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
        child: TextFormField(
          initialValue: q,
          decoration: InputDecoration(
            hintText: 'Search products or shops...',
            prefixIcon: const Icon(Icons.search, color: Colors.white60),
            suffixIcon: q.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, color: Colors.white60),
                    onPressed: () {
                      setState(() => q = '');
                      load();
                    },
                  )
                : null,
          ),
          onChanged: (v) {
            q = v;
            load();
          },
        ),
      );

  Widget categoryStrip() => SizedBox(
        height: 36,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          children: [
            for (final c in categories)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(c),
                  selected: c == category,
                  selectedColor: yellow,
                  backgroundColor: softDark,
                  side: BorderSide.none,
                  labelStyle: TextStyle(
                    color: c == category ? charcoal : Colors.white70,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                  onSelected: (_) => setState(() {
                    category = c;
                    pick = 0;
                  }),
                ),
              ),
          ],
        ),
      );

  Widget notifyButton() => FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: charcoal),
        icon: const Icon(Icons.notifications_active_outlined),
        onPressed: q.trim().isEmpty
            ? null
            : () async {
                try {
                  await api('/alerts', method: 'POST', body: {'text': q});
                } catch (_) {}
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('We’ll notify you as soon as "$q" is posted')),
                  );
                }
              },
        label: Text(q.trim().isEmpty ? 'Type something to get notified' : 'Notify me when "$q" is posted'),
      );

  Widget stage(List<Map<String, dynamic>> visible) => LayoutBuilder(builder: (context, box) {
        if (loading) return const BuddyLoadingState(message: 'Finding nearby sellers...');
        if (error != null) return BuddyErrorState(message: error!, onRetry: load);
        if (visible.isEmpty) {
          return BuddyEmptyState(
            icon: Icons.search_off,
            title: 'Nobody has it yet',
            subtitle: 'Try another category or ask Buddy to notify you when it is posted.',
            action: notifyButton(),
          );
        }
        final hero = visible[pick % visible.length];
        final sellers = {for (final i in visible.reversed) i['seller_id']: i}.values.toList().reversed.take(6).toList();
        const spots = [
          Offset(.20, .15),
          Offset(.79, .14),
          Offset(.85, .50),
          Offset(.77, .84),
          Offset(.22, .85),
          Offset(.15, .50),
        ];
        final size = (box.maxWidth * .44).clamp(155.0, 200.0);
        return Stack(children: [
          Positioned.fill(child: CustomPaint(painter: Rings())),
          Center(
            child: GestureDetector(
              onTap: () => open(context, ProductScreen(hero)),
              child: Container(
                width: size,
                height: size,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: charcoal,
                  border: Border.all(color: Colors.white, width: 6),
                  boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 32, offset: Offset(0, 14))],
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ProductArtwork(
                      name: hero['name'] ?? '',
                      category: hero['category'],
                      photoUrl: hero['photo'],
                      iconSize: 40,
                    ),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.1),
                            Colors.black.withValues(alpha: 0.78),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (hero['boosted'] == true)
                            Container(
                              margin: const EdgeInsets.only(bottom: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(color: yellow, borderRadius: BorderRadius.circular(12)),
                              child: const Text('BOOSTED', style: TextStyle(color: charcoal, fontSize: 10, fontWeight: FontWeight.w800)),
                            ),
                          Text(
                            hero['name'] ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13),
                          ),
                          Text(
                            'K${hero['price']}',
                            style: const TextStyle(color: yellow, fontWeight: FontWeight.w800, fontSize: 15),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          for (var k = 0; k < sellers.length; k++)
            bubble(sellers[k], k, Offset(spots[k].dx * box.maxWidth, spots[k].dy * box.maxHeight)),
        ]);
      });

  Widget bubble(Map<String, dynamic> s, int k, Offset home) {
    final at = home + (drag[k] ?? Offset.zero);
    return AnimatedPositioned(
      key: ValueKey(s['seller_id']),
      duration: Duration(milliseconds: drag.containsKey(k) ? 0 : 600),
      curve: Curves.elasticOut,
      left: at.dx - 60,
      top: at.dy - 45,
      width: 120,
      child: AnimatedBuilder(
        animation: _bobCtrl,
        builder: (_, child) {
          final dy = drag.containsKey(k) ? 0.0 : sin((_bobCtrl.value + k * 0.17) * 2 * pi) * 7.0;
          return Transform.translate(offset: Offset(0, dy), child: child);
        },
        child: GestureDetector(
          onTap: () => open(context, ShopScreen(s['seller_id'])),
          onPanUpdate: (d) => setState(() => drag[k] = (drag[k] ?? Offset.zero) + d.delta),
          onPanEnd: (_) => setState(() => drag.remove(k)),
          child: Column(children: [
            avatar(s['seller_id'], s['seller'], picture: s['picture'], r: 28),
            const SizedBox(height: 2),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 8, offset: Offset(0, 3))],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(
                  child: Text(
                    '${s['seller'].toString().split(RegExp(r'[._]'))[0]} K${s['price']}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: charcoal, fontSize: 11, fontWeight: FontWeight.w800),
                  ),
                ),
                if (s['verified'] == true) const Padding(padding: EdgeInsets.only(left: 2), child: Icon(Icons.verified, size: 13, color: Colors.blue)),
              ]),
            ),
            if (s['km'] != null)
              Container(
                margin: const EdgeInsets.only(top: 2),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(color: charcoal.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(10)),
                child: Text('${s['km']} km', style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w600)),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _nearbyRail(List<Map<String, dynamic>> visible) => Container(
        width: 340,
        margin: const EdgeInsets.only(right: 14),
        decoration: BoxDecoration(
          color: softDark,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.white10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
              child: Row(
                children: [
                  const Text('Nearby Deals', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const Spacer(),
                  Text('${visible.length} live', style: const TextStyle(color: yellow, fontSize: 12, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                itemCount: visible.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, idx) {
                  final i = visible[idx];
                  return InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => open(context, ProductScreen(i)),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: charcoal,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 56,
                            height: 56,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: ProductArtwork(name: i['name'], category: i['category'], photoUrl: i['photo'], iconSize: 24),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(i['name'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text(
                                  '${i['seller']} • ${i['km'] ?? '?'} km',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          Text('K${i['price']}', style: const TextStyle(color: yellow, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );

  Widget discover() {
    final visible = _filteredItems;
    final wide = MediaQuery.of(context).size.width >= 900;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
        child: Row(children: [
          const Logo(38),
          const SizedBox(width: 10),
          const Expanded(
            child: Text('Buddy', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          ),
          IconButton(
            tooltip: 'Clips',
            style: IconButton.styleFrom(backgroundColor: softDark),
            icon: const Icon(Icons.movie_creation_outlined, color: Colors.white, size: 20),
            onPressed: () => open(context, ClipsScreen(items: items)),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Notifications',
            style: IconButton.styleFrom(backgroundColor: softDark),
            icon: Badge(
              isLabelVisible: unread > 0,
              backgroundColor: Colors.redAccent,
              label: Text('$unread'),
              child: const Icon(Icons.notifications_outlined, color: yellow, size: 20),
            ),
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()));
              count();
            },
          ),
          const SizedBox(width: 8),
          if (user != null)
            InkWell(
              onTap: () => setState(() => tab = 3),
              child: avatar(user!['id'], user!['username'], picture: user!['picture'], r: 17),
            ),
        ]),
      ),
      search(),
      categoryStrip(),
      const SizedBox(height: 10),
      Expanded(
        child: Row(
          children: [
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 14),
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: const Color(0xFF1B1B1E),
                  borderRadius: BorderRadius.circular(34),
                  border: Border.all(color: Colors.white10),
                ),
                child: stage(visible),
              ),
            ),
            if (wide && visible.isNotEmpty) _nearbyRail(visible),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Tap a face to visit their shop', style: TextStyle(color: Colors.white60, fontSize: 13)),
            const SizedBox(width: 10),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: softDark,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              onPressed: visible.isEmpty ? null : () => setState(() => pick++),
              child: const Text('Next item', style: TextStyle(fontSize: 13)),
            ),
          ],
        ),
      ),
    ]);
  }

  Widget results() {
    final found = _filteredItems;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Column(children: [
          search(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                ChoiceChip(
                  label: Text('Products (${found.length})'),
                  selected: searchTab == 'Products',
                  selectedColor: yellow,
                  labelStyle: TextStyle(color: searchTab == 'Products' ? charcoal : Colors.white, fontWeight: FontWeight.w700),
                  onSelected: (_) => setState(() => searchTab = 'Products'),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text('Shops (${shops.length})'),
                  selected: searchTab == 'Shops',
                  selectedColor: yellow,
                  labelStyle: TextStyle(color: searchTab == 'Shops' ? charcoal : Colors.white, fontWeight: FontWeight.w700),
                  onSelected: (_) => setState(() => searchTab = 'Shops'),
                ),
              ],
            ),
          ),
          if (searchTab == 'Products') ...[
            const SizedBox(height: 8),
            categoryStrip(),
          ],
          const SizedBox(height: 8),
          Expanded(
            child: loading
                ? const BuddyLoadingState(message: 'Searching Buddy...')
                : searchTab == 'Products'
                    ? found.isEmpty
                        ? BuddyEmptyState(
                            icon: Icons.search_off,
                            title: 'No matching products',
                            subtitle: 'Get an instant alert as soon as a seller posts this item.',
                            action: notifyButton(),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(14),
                            itemCount: found.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (_, idx) {
                              final i = found[idx];
                              return Card(
                                child: ListTile(
                                  contentPadding: const EdgeInsets.all(10),
                                  leading: SizedBox(
                                    width: 58,
                                    height: 58,
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(14),
                                      child: ProductArtwork(name: i['name'], category: i['category'], photoUrl: i['photo'], iconSize: 24),
                                    ),
                                  ),
                                  title: Text('${i['name']} • K${i['price']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                                  subtitle: Text([i['seller'], i['area'], if (i['km'] != null) '${i['km']} km'].join(' • ')),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (i['boosted'] == true) const Icon(Icons.bolt, color: yellow, size: 18),
                                      if (i['verified'] == true) const Icon(Icons.verified, color: Colors.blue, size: 18),
                                    ],
                                  ),
                                  onTap: () => open(context, ProductScreen(i)),
                                ),
                              );
                            },
                          )
                    : shops.isEmpty
                        ? const BuddyEmptyState(
                            icon: Icons.storefront_outlined,
                            title: 'No matching shops',
                            subtitle: 'Try searching by seller username or area.',
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(14),
                            itemCount: shops.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (_, idx) {
                              final s = shops[idx];
                              return Card(
                                child: ListTile(
                                  contentPadding: const EdgeInsets.all(12),
                                  leading: avatar(s['id'], s['username'], picture: s['picture'], r: 22),
                                  title: Row(
                                    children: [
                                      Text(s['username'], style: const TextStyle(fontWeight: FontWeight.w800)),
                                      if (s['verified'] == true)
                                        const Padding(
                                          padding: EdgeInsets.only(left: 6),
                                          child: Icon(Icons.verified, color: Colors.blue, size: 16),
                                        ),
                                    ],
                                  ),
                                  subtitle: Text([
                                    s['location'],
                                    if (s['km'] != null) '${s['km']} km',
                                    if (s['followers'] != null) '${s['followers']} followers',
                                  ].join(' • ')),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => open(context, ShopScreen(s['id'])),
                                ),
                              );
                            },
                          ),
          ),
        ]),
      ),
    );
  }

  Widget nav(int i, IconData icon, String label) => Expanded(
        child: InkWell(
          onTap: () => setState(() => tab = i),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: tab == i ? yellow : Colors.white60),
            Text(label, style: TextStyle(color: tab == i ? yellow : Colors.white60, fontSize: 12, fontWeight: tab == i ? FontWeight.w700 : FontWeight.w500)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: switch (tab) {
            1 => results(),
            2 => const InboxScreen(),
            3 => const AccountScreen(),
            _ => discover(),
          },
        ),
        bottomNavigationBar: Material(
          color: charcoal,
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 68,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  nav(0, Icons.home_outlined, 'Home'),
                  nav(1, Icons.search, 'Search'),
                  Expanded(
                    child: Center(
                      heightFactor: 1,
                      child: SizedBox(
                        width: 52,
                        height: 52,
                        child: IconButton.filled(
                          tooltip: 'Sell',
                          iconSize: 26,
                          style: IconButton.styleFrom(
                            backgroundColor: yellow,
                            foregroundColor: charcoal,
                            shape: const CircleBorder(),
                          ),
                          icon: const Icon(Icons.add),
                          onPressed: () async {
                            await Navigator.push(context, MaterialPageRoute(builder: (_) => const SellScreen()));
                            load();
                          },
                        ),
                      ),
                    ),
                  ),
                  nav(2, Icons.mail_outline, 'Messages'),
                  nav(3, Icons.sentiment_satisfied_alt, 'Profile'),
                ],
              ),
            ),
          ),
        ),
      );
}
