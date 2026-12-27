import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../api.dart';
import '../main.dart';
import 'shop.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(user!['username'])),
        body: FutureBuilder(
          future: api('/notifications'),
          builder: (context, snap) => ListView(children: [
            ListTile(title: const Text('My shop and listings'), onTap: () => open(context, ShopScreen(user!['id']))),
            ListTile(
              title: const Text('Get verified'),
              subtitle: const Text('Take a selfie, then a photo of your NRC. Only the Buddy team sees them.'),
              onTap: () => attempt(context, () async {
                final picker = ImagePicker();
                final selfie = await picker.pickImage(source: ImageSource.camera, maxWidth: 1200, imageQuality: 80);
                if (selfie == null) return;
                final nrc = await picker.pickImage(source: ImageSource.camera, maxWidth: 1600, imageQuality: 85);
                if (nrc == null) return;
                await upload('/verification', {'selfie': selfie, 'nrc': nrc});
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sent for review')));
              }),
            ),
            const Divider(),
            for (final n in snap.data ?? []) ListTile(title: Text(n['text'])),
          ]),
        ),
      );
}
