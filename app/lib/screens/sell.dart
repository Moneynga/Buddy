import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../api.dart';
import '../main.dart';

class SellScreen extends StatefulWidget {
  const SellScreen({super.key});
  @override
  State<SellScreen> createState() => _SellState();
}

class _SellState extends State<SellScreen> {
  final name = TextEditingController(), price = TextEditingController(), about = TextEditingController();
  String category = 'Clothes';
  final photos = <XFile>[];

  Future<void> post() => attempt(context, () async {
        if (photos.length < 3) throw 'Add at least 3 photos';
        final l = await api('/listings', method: 'POST', body: {
          'name': name.text.trim(), 'price': price.text.trim(), 'category': category, 'description': about.text,
        });
        for (final p in photos) {
          await upload('/listings/${l['id']}/photo', {'file': p});
        }
        final r = await api('/listings/${l['id']}/submit', method: 'POST');
        if (mounted && r['status'] == 'pending') {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sent to the Buddy team for approval')));
        }
        if (mounted) Navigator.pop(context);
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Sell something')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          OutlinedButton(
            onPressed: () async {
              final x = await ImagePicker().pickImage(
                  source: photos.isEmpty ? ImageSource.camera : ImageSource.gallery, maxWidth: 1200, imageQuality: 80);
              if (x != null) setState(() => photos.add(x));
            },
            child: Text(photos.isEmpty ? 'Take the first photo' : 'Add photo (${photos.length} of at least 3)'),
          ),
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Product name')),
          TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price (K)')),
          DropdownButton<String>(
            value: category,
            isExpanded: true,
            items: [for (final c in ['Clothes', 'Shoes', 'Phones', 'Electronics', 'Bags', 'Accessories', 'Other']) DropdownMenuItem(value: c, child: Text(c))],
            onChanged: (v) => setState(() => category = v!),
          ),
          TextField(controller: about, maxLines: 3, decoration: const InputDecoration(labelText: 'Description')),
          const SizedBox(height: 20),
          FilledButton(onPressed: post, child: const Text('Post listing')),
        ]),
      );
}
