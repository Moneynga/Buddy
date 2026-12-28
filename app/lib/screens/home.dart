import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../api.dart';
import '../location.dart';
import '../main.dart';
import '../sample_data.dart';
import '../widgets.dart';
import 'account.dart';
import 'inbox.dart';
import 'product.dart';
import 'sell.dart';
import 'shop.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeState();
}

class _HomeState extends State<HomeScreen> {
  List items = [];
  List shops = [];
  String q = '';
  String category = 'All';
  String searchTab = 'Products'; // 'Products' | 'Shops'
  int pick = 0;
  int tab = 0;
  int unread = 0;
  bool loading = true;
  String? error;
  bool usingSample = false;
  final drag = <int, Offset>{};
  WebSocketChannel? ws;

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
          items = SampleData.listings;
          shops = SampleData.shops;
          usingSample = true;
          loading = false;
          pick = 0;
          drag.clear();
        });
      } else {
        setState(() {
          items = list;
          shops = _deriveShops(list);
          usingSample = false;
          loading = false;
          pick = 0;
          drag.clear();
        });
      }
    } catch (e) {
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
        usingSample = true;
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

  Widget search() => Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
        child: TextFormField(
          initialValue: q,
          decoration: InputDecoration(
            hintText: 'Search products or shops',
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

  Widget notifyButton() => FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: charcoal),
        icon: const Icon(Icons.notifications_active_outlined),
        onPressed: q.trim().isEmpty
            ? null
            : () => attempt(context, () async {
                  await api('/alerts', method: 'POST', body: {'text': q});
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('We’ll tell you when "$q" is posted')),
                    );
                  }
                }),
        label: Text(q.trim().isEmpty ? 'Type something to get notified' : 'Notify me when "$q" is posted'),
      );

  Widget stage() => LayoutBuilder(builder: (context, box) {
        if (loading) return const BuddyLoadingState(message: 'Finding nearby sellers...');
        if (error != null) return BuddyErrorState(message: error!, onRetry: load);
        if (items.isEmpty) {
          return BuddyEmptyState(
            icon: Icons.search_off,
            title: 'Nothing nearby yet',
            subtitle: 'Try another search or ask Buddy to notify you when it is posted.',
            action: notifyButton(),
          );
        }
        final hero = items[pick % items.length];
        final sellers = {for (final i in items.reversed) i['seller_id']: i}.values.toList().reversed.take(6).toList();
        const spots = [
          Offset(.2, .14),
          Offset(.78, .12),
          Offset(.84, .5),
          Offset(.76, .85),
          Offset(.23, .86),
          Offset(.16, .5),
        ];
        final size = (box.maxWidth * .46).clamp(135.0, 200.0);
        return Stack(children: [
          Positioned.fill(child: CustomPaint(painter: Rings())),
          Center(
            child: GestureDetector(
              onTap: () => open(context, ProductScreen(Map<String, dynamic>.from(hero))),
              child: Container(
                width: size,
                height: size,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: charcoal,
                  border: Border.all(color: Colors.white, width: 8),
                  boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 32, offset: Offset(0, 16))],
                  image: hero['photo'] == null
                      ? null
                      : DecorationImage(image: NetworkImage('$base${hero['photo']}'), fit: BoxFit.cover, opacity: .55),
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (hero['photo'] == null) const Icon(Icons.shopping_bag, color: yellow, size: 36),
                  const SizedBox(height: 4),
                  Text(
                    hero['name'],
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                  Text(
                    'K${hero['price']}${hero['boosted'] == true ? ' • Boosted' : ''}',
                    style: const TextStyle(color: yellow, fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                ]),
              ),
            ),
          ),
          for (var k = 0; k < sellers.length; k++)
            bubble(sellers[k], k, Offset(spots[k].dx * box.maxWidth, spots[k].dy * box.maxHeight)),
        ]);
      });

  Widget bubble(Map s, int k, Offset home) {
    final at = home + (drag[k] ?? Offset.zero);
    return AnimatedPositioned(
      key: ValueKey(s['seller_id']),
      duration: Duration(milliseconds: drag.containsKey(k) ? 0 : 600),
      curve: Curves.elasticOut,
      left: at.dx - 60,
      top: at.dy - 45,
      width: 120,
      child: GestureDetector(
        onTap: () => open(context, ShopScreen(s['seller_id'])),
        onPanUpdate: (d) => setState(() => drag[k] = (drag[k] ?? Offset.zero) + d.delta),
        onPanEnd: (_) => setState(() => drag.remove(k)),
        child: Column(children: [
          avatar(s['seller_id'], s['seller'], picture: s['picture']),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                child: Text(
                  '${s['seller'].toString().split(RegExp(r'[._]'))[0]} K${s['price']}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: charcoal, fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
              if (s['verified'] == true) const Padding(padding: EdgeInsets.only(left: 2), child: Icon(Icons.verified, size: 14, color: Colors.blue)),
            ]),
          ),
          if (s['km'] != null)
            Container(
              margin: const EdgeInsets.only(top: 2),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(color: charcoal.withValues(alpha: 0.8), borderRadius: BorderRadius.circular(10)),
              child: Text('${s['km']} km', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
            ),
        ]),
      ),
    );
  }

  Widget discover() => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: Row(children: [
            const Logo(42),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Buddy', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                  if (usingSample)
                    const Text('Preview mode • sample listings', style: TextStyle(fontSize: 11, color: yellow)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Notifications',
              icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.notifications)),
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()));
                count();
              },
            ),
            if (user != null)
              InkWell(
                onTap: () => setState(() => tab = 3),
                child: avatar(user!['id'], user!['username'], picture: user!['picture'], r: 18),
              ),
          ]),
        ),
        search(),
        Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 14),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: yellow, borderRadius: BorderRadius.circular(34)),
            child: stage(),
          ),
        ),
        TextButton.icon(
          onPressed: items.isEmpty ? null : () => setState(() => pick++),
          icon: const Icon(Icons.swipe, size: 18),
          label: const Text('Tap center item to inspect • Next item'),
        ),
      ]);

  Widget results() {
    final found = items.where((i) => category == 'All' || i['category'] == category).toList();
    return Column(children: [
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
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            children: [
              for (final c in ['All', 'Clothes', 'Shoes', 'Phones', 'Electronics', 'Bags', 'Accessories', 'Other'])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(c),
                    selected: c == category,
                    selectedColor: yellow,
                    labelStyle: TextStyle(color: c == category ? charcoal : Colors.white),
                    onSelected: (_) => setState(() => category = c),
                  ),
                ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 6),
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
                    : ListView.builder(
                        itemCount: found.length,
                        itemBuilder: (_, idx) {
                          final i = found[idx];
                          return ListTile(
                            leading: avatar(i['seller_id'], i['seller'], picture: i['picture'], r: 22),
                            title: Text('${i['name']} • K${i['price']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text([i['seller'], i['area'], if (i['km'] != null) '${i['km']} km'].join(' • ')),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (i['boosted'] == true) const Icon(Icons.bolt, color: yellow, size: 18),
                                if (i['verified'] == true) const Icon(Icons.verified, color: Colors.blue, size: 18),
                              ],
                            ),
                            onTap: () => open(context, ProductScreen(Map<String, dynamic>.from(i))),
                          );
                        },
                      )
                : shops.isEmpty
                    ? BuddyEmptyState(
                        icon: Icons.storefront_outlined,
                        title: 'No matching shops',
                        subtitle: 'Try searching by seller username or area.',
                      )
                    : ListView.builder(
                        itemCount: shops.length,
                        itemBuilder: (_, idx) {
                          final s = shops[idx];
                          return ListTile(
                            leading: avatar(s['id'], s['username'], picture: s['picture'], r: 22),
                            title: Row(
                              children: [
                                Text(s['username'], style: const TextStyle(fontWeight: FontWeight.w700)),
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
                          );
                        },
                      ),
      ),
    ]);
  }

  Widget nav(int i, IconData icon, String label) => Expanded(
        child: InkWell(
          onTap: () => setState(() => tab = i),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: tab == i ? yellow : Colors.white60),
            Text(label, style: TextStyle(color: tab == i ? yellow : Colors.white60, fontSize: 12)),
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
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                nav(0, Icons.home_outlined, 'Home'),
                nav(1, Icons.search, 'Search'),
                Expanded(
                  child: IconButton.filled(
                    tooltip: 'Sell',
                    iconSize: 30,
                    style: IconButton.styleFrom(backgroundColor: yellow, foregroundColor: charcoal),
                    icon: const Icon(Icons.add),
                    onPressed: () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => const SellScreen()));
                      load();
                    },
                  ),
                ),
                nav(2, Icons.mail_outline, 'Messages'),
                nav(3, Icons.sentiment_satisfied_alt, 'Profile'),
              ]),
            ),
          ),
        ),
      );
}
