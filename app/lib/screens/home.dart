import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../api.dart';
import '../location.dart';
import '../main.dart';
import '../widgets.dart';
import 'account.dart';
import 'inbox.dart';
import 'sell.dart';
import 'shop.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeState();
}

class _HomeState extends State<HomeScreen> {
  List items = [];
  String q = '', category = 'All';
  int pick = 0, tab = 0, unread = 0;
  final drag = <int, Offset>{};
  late final WebSocketChannel ws;

  @override
  void initState() {
    super.initState();
    locate().then((at) => api('/me/location', method: 'POST', body: at)).catchError((_) {}).whenComplete(load);
    count();
    ws = WebSocketChannel.connect(Uri.parse('${base.replaceFirst('http', 'ws')}/ws'));
    ws.sink.add(token!);
    ws.stream.listen((m) {
      final d = jsonDecode(m);
      if (d['type'] == 'notification' && mounted) {
        setState(() => unread++);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['text'])));
      }
    }, onError: (_) {});
  }

  @override
  void dispose() {
    ws.sink.close();
    super.dispose();
  }

  Future<void> count() => attempt(context, () async {
        final List n = await api('/notifications');
        if (mounted) setState(() => unread = n.where((x) => !x['read']).length);
      });

  Future<void> load() => attempt(context, () async {
        final asked = q;
        final r = await api('/listings?q=${Uri.encodeQueryComponent(asked)}');
        if (mounted && asked == q) setState(() { items = r; pick = 0; drag.clear(); });
      });

  Widget search() => Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
        child: TextFormField(
          initialValue: q,
          decoration: const InputDecoration(hintText: 'Search products or shops'),
          onChanged: (v) { q = v; load(); },
        ),
      );

  Widget notifyButton() => FilledButton(
        style: FilledButton.styleFrom(backgroundColor: charcoal, foregroundColor: yellow),
        onPressed: q.trim().isEmpty ? null : () => attempt(context, () async {
          await api('/alerts', method: 'POST', body: {'text': q});
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('We’ll tell you when $q is posted')));
        }),
        child: const Text('Notify me when it’s posted'),
      );

  Widget stage() => LayoutBuilder(builder: (context, box) {
        if (items.isEmpty) return Center(child: notifyButton());
        final hero = items[pick % items.length];
        final sellers = {for (final i in items.reversed) i['seller_id']: i}.values.toList().reversed.take(6).toList();
        const spots = [Offset(.2, .14), Offset(.78, .12), Offset(.84, .5), Offset(.76, .85), Offset(.23, .86), Offset(.16, .5)];
        final size = (box.maxWidth * .46).clamp(130.0, 200.0);
        return Stack(children: [
          Positioned.fill(child: CustomPaint(painter: Rings())),
          Center(
            child: GestureDetector(
              onTap: () => open(context, ShopScreen(hero['seller_id'])),
              child: Container(
                width: size, height: size,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: charcoal,
                  border: Border.all(color: Colors.white, width: 8),
                  boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 32, offset: Offset(0, 16))],
                  image: hero['photo'] == null ? null : DecorationImage(image: NetworkImage('$base${hero['photo']}'), fit: BoxFit.cover, opacity: .55),
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (hero['photo'] == null) const Icon(Icons.shopping_bag, color: yellow, size: 40),
                  Text(hero['name'], maxLines: 2, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                  Text('K${hero['price']}${hero['boosted'] ? '  Boosted' : ''}', style: const TextStyle(color: yellow, fontWeight: FontWeight.w800)),
                ]),
              ),
            ),
          ),
          for (var k = 0; k < sellers.length; k++) bubble(sellers[k], k, Offset(spots[k].dx * box.maxWidth, spots[k].dy * box.maxHeight)),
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
              Flexible(child: Text('${s['seller'].split(RegExp(r'[._]'))[0]} K${s['price']}', overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: charcoal, fontSize: 12, fontWeight: FontWeight.w700))),
              if (s['verified']) const Icon(Icons.verified, size: 14, color: Colors.blue),
            ]),
          ),
          if (s['km'] != null) Text('${s['km']} km', style: const TextStyle(color: charcoal, fontSize: 11)),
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
            const Expanded(child: Text('Buddy', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800))),
            IconButton(
              tooltip: 'Notifications',
              icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.notifications)),
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()));
                count();
              },
            ),
            InkWell(onTap: () => setState(() => tab = 3), child: avatar(user!['id'], user!['username'], picture: user!['picture'], r: 18)),
          ]),
        ),
        search(),
        Expanded(child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 14),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: yellow, borderRadius: BorderRadius.circular(34)),
          child: stage(),
        )),
        TextButton(onPressed: () => setState(() => pick++), child: const Text('Tap a face to visit their shop. Next item')),
      ]);

  Widget results() {
    final found = items.where((i) => category == 'All' || i['category'] == category).toList();
    return Column(children: [
      search(),
      SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
        for (final c in ['All', 'Clothes', 'Shoes', 'Phones', 'Electronics', 'Bags', 'Accessories'])
          Padding(padding: const EdgeInsets.only(left: 8), child: ChoiceChip(label: Text(c), selected: c == category, onSelected: (_) => setState(() => category = c))),
      ])),
      Expanded(child: ListView(children: [
        for (final i in found)
          ListTile(
            leading: avatar(i['seller_id'], i['seller'], picture: i['picture'], r: 20),
            title: Text('${i['name']}, K${i['price']}'),
            subtitle: Text([i['seller'], i['area'], if (i['km'] != null) '${i['km']} km'].join(', ')),
            trailing: i['verified'] ? const Icon(Icons.verified, color: Colors.blue) : null,
            onTap: () => open(context, ShopScreen(i['seller_id'])),
          ),
        if (found.isEmpty) Center(child: notifyButton()),
      ])),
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
        body: SafeArea(child: switch (tab) { 1 => results(), 2 => const InboxScreen(), 3 => const AccountScreen(), _ => discover() }),
        bottomNavigationBar: Material(
          color: charcoal,
          child: SafeArea(child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              nav(0, Icons.home_outlined, 'Home'),
              nav(1, Icons.search, 'Search'),
              Expanded(child: IconButton.filled(
                tooltip: 'Sell',
                iconSize: 30,
                style: IconButton.styleFrom(backgroundColor: yellow, foregroundColor: charcoal),
                icon: const Icon(Icons.add),
                onPressed: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const SellScreen()));
                  load();
                },
              )),
              nav(2, Icons.mail_outline, 'Messages'),
              nav(3, Icons.sentiment_satisfied_alt, 'Profile'),
            ]),
          )),
        ),
      );
}
