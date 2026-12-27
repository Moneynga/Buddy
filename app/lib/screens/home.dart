import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../api.dart';
import '../main.dart';
import 'account.dart';
import 'admin.dart';
import 'auth.dart';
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
  String q = '';
  int pick = 0, tab = 0;
  final drag = <int, Offset>{};
  late final WebSocketChannel ws;

  @override
  void initState() {
    super.initState();
    load();
    ws = WebSocketChannel.connect(Uri.parse('${base.replaceFirst('http', 'ws')}/ws'));
    ws.sink.add(token!);
    ws.stream.listen((m) {
      final d = jsonDecode(m);
      if (d['type'] == 'notification' && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['text'])));
      }
    }, onError: (_) {});
  }

  @override
  void dispose() {
    ws.sink.close();
    super.dispose();
  }

  Future<void> load() => attempt(context, () async {
        final asked = q;
        final r = await api('/listings?q=${Uri.encodeQueryComponent(asked)}');
        if (mounted && asked == q) setState(() { items = r; pick = 0; drag.clear(); });
      });

  Widget stage() => LayoutBuilder(builder: (context, box) {
        if (items.isEmpty) {
          return Center(
            child: FilledButton(
              onPressed: q.isEmpty ? null : () => attempt(context, () => api('/alerts', method: 'POST', body: {'text': q})),
              style: FilledButton.styleFrom(backgroundColor: charcoal, foregroundColor: yellow, disabledBackgroundColor: Colors.white, disabledForegroundColor: charcoal),
              child: Text(q.isEmpty ? 'No listings yet' : 'Notify me when it’s posted'),
            ),
          );
        }
        final hero = items[pick % items.length];
        final sellers = {for (final i in items) i['seller_id']: i}.values.take(6).toList();
        final centre = Offset(box.maxWidth / 2, box.maxHeight / 2);
        final radius = min(box.maxWidth, box.maxHeight) / 2 - 45;
        return Stack(children: [
          Center(
            child: GestureDetector(
              onTap: () => setState(() => pick++),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                child: Container(
                  key: ValueKey(hero['id']),
                  width: 176, height: 176,
                  padding: const EdgeInsets.all(14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: charcoal,
                    border: Border.all(color: Colors.white, width: 6),
                    boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 32, offset: Offset(0, 16))],
                    image: hero['photo'] == null ? null : DecorationImage(image: NetworkImage('$base${hero['photo']}'),
                        fit: BoxFit.cover, colorFilter: const ColorFilter.mode(Colors.black45, BlendMode.darken)),
                  ),
                  child: Text('${hero['name']}\nK${hero['price']}${hero['boosted'] ? '\nBoosted' : ''}',
                      maxLines: 4, textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          ),
          for (var k = 0; k < sellers.length; k++) bubble(sellers[k], k, centre + Offset.fromDirection(k * 2 * pi / sellers.length - pi / 2, radius)),
        ]);
      });

  Widget bubble(Map s, int k, Offset home) {
    final at = home + (drag[k] ?? Offset.zero);
    return AnimatedPositioned(
      key: ValueKey(s['seller_id']),
      duration: Duration(milliseconds: drag.containsKey(k) ? 0 : 500),
      curve: Curves.elasticOut,
      left: at.dx - 40,
      top: at.dy - 40,
      child: GestureDetector(
        onTap: () => open(context, ShopScreen(s['seller_id'])),
        onPanUpdate: (d) => setState(() => drag[k] = (drag[k] ?? Offset.zero) + d.delta),
        onPanEnd: (_) => setState(() => drag.remove(k)),
        child: Container(
          width: 80, height: 80,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white,
              border: Border.all(color: charcoal, width: 3),
              boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 18, offset: Offset(0, 8))]),
          child: Text(s['seller'], maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: charcoal, fontWeight: FontWeight.w700, fontSize: 12)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Buddy'), actions: [
          if (user!['is_admin'])
            IconButton(tooltip: 'Admin', icon: const Icon(Icons.shield), onPressed: () => open(context, const AdminScreen())),
          IconButton(tooltip: 'Log out', icon: const Icon(Icons.logout), onPressed: () async {
            await logout();
            if (context.mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
          }),
        ]),
        body: switch (tab) {
          1 => const InboxScreen(),
          2 => const AccountScreen(),
          _ => Column(children: [
              Padding(padding: const EdgeInsets.all(12), child: SearchBar(
                  elevation: const WidgetStatePropertyAll(0), leading: const Icon(Icons.search),
                  hintText: 'Search products or shops', onChanged: (v) { q = v; load(); })),
              Expanded(child: Container(
                margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: yellow, borderRadius: BorderRadius.circular(36)),
                child: stage(),
              )),
            ]),
        },
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.bubble_chart), label: 'Discover'),
            NavigationDestination(icon: Icon(Icons.chat_bubble), label: 'Chats'),
            NavigationDestination(icon: Icon(Icons.person), label: 'Account'),
          ],
        ),
        floatingActionButton: tab != 0 ? null : FloatingActionButton.extended(
          label: const Text('Sell'),
          icon: const Icon(Icons.add),
          onPressed: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => const SellScreen()));
            load();
          },
        ),
      );
}
