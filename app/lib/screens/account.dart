import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../api.dart';
import '../location.dart';
import '../main.dart';
import '../widgets.dart';
import 'admin.dart';
import 'auth.dart';
import 'shop.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  Widget row(String title, IconData icon, VoidCallback onTap) => ListTile(leading: Icon(icon), title: Text(title), onTap: onTap);

  void say(BuildContext c, String m) {
    if (c.mounted) ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) => ListView(children: [
        const SizedBox(height: 20),
        Center(child: avatar(user!['id'], user!['username'], picture: user!['picture'], r: 44)),
        Center(child: Text(user!['username'], style: Theme.of(context).textTheme.headlineSmall)),
        Center(child: Text(user!['location'])),
        row('My shop and listings', Icons.storefront, () => open(context, ShopScreen(user!['id']))),
        row('Use my current location', Icons.my_location, () => attempt(context, () async {
              await api('/me/location', method: 'POST', body: await locate());
              if (context.mounted) say(context, 'Location updated');
            })),
        row('Get verified (selfie, then NRC)', Icons.verified, () => attempt(context, () async {
              final picker = ImagePicker();
              final selfie = await picker.pickImage(source: ImageSource.camera, maxWidth: 1200, imageQuality: 80);
              if (selfie == null) return;
              final nrc = await picker.pickImage(source: ImageSource.camera, maxWidth: 1600, imageQuality: 85);
              if (nrc == null) return;
              await upload('/verification', {'selfie': selfie, 'nrc': nrc});
              if (context.mounted) say(context, 'Sent for review');
            })),
        if (user!['is_admin']) row('Admin', Icons.shield, () => open(context, const AdminScreen())),
        row('Log out', Icons.logout, () async {
          await logout();
          if (context.mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
        }),
      ]);
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsState();
}

class _NotificationsState extends State<NotificationsScreen> {
  late final data = fetch();
  Future<List> fetch() async {
    final List n = await api('/notifications');
    await api('/notifications/read', method: 'POST');
    return n;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: FutureBuilder(
          future: data,
          builder: (context, snap) => ListView(children: [
            for (final n in snap.data ?? []) ListTile(title: Text(n['text'])),
          ]),
        ),
      );
}
