import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../api.dart';
import '../main.dart';
import '../widgets.dart';
import 'review.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminState();
}

class _AdminState extends State<AdminScreen> {
  int section = 0;
  bool loading = true;
  String? error;

  List<Map<String, dynamic>> users = [];
  List<Map<String, dynamic>> boosts = [];
  Map<String, dynamic> queue = {'ids': [], 'listings': []};
  List<Map<String, dynamic>> reports = [];
  List<Map<String, dynamic>> auditLogs = [];
  Map<String, dynamic> stats = {};

  String accountQuery = '';
  String accountFilter = 'All'; // All | Active | Suspended
  String boostFilter = 'All'; // All | pending | active | refunded
  String auditRange = 'All'; // All | Today | 7d | 30d
  String auditQuery = '';

  @override
  void initState() {
    super.initState();
    if (user?['is_admin'] == true) {
      load();
    } else {
      loading = false;
    }
  }

  Future<void> load() async {
    if (mounted) setState(() { loading = true; error = null; });
    try {
      final results = await Future.wait([
        api('/admin/users'),
        api('/admin/boosts'),
        api('/admin/queue'),
        api('/admin/overview'),
        api('/admin/reports'),
        api('/admin/audit'),
      ]);
      if (!mounted) return;
      setState(() {
        users = List<Map<String, dynamic>>.from(results[0] as List);
        boosts = List<Map<String, dynamic>>.from(results[1] as List);
        queue = Map<String, dynamic>.from(results[2] as Map);
        stats = Map<String, dynamic>.from(results[3] as Map);
        reports = List<Map<String, dynamic>>.from(results[4] as List);
        auditLogs = List<Map<String, dynamic>>.from(results[5] as List);
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = '$e';
        loading = false;
      });
    }
  }

  Future<void> act(String path, {String? logAction}) async {
    await attempt(context, () async {
      await api(path, method: 'POST');
      await load();
    });
  }

  Future<void> refund(int id) async {
    final ref = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Record refund'),
        content: TextField(controller: ref, decoration: const InputDecoration(labelText: 'Refund transaction ID')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Record refund')),
        ],
      ),
    );
    if (ok == true && ref.text.trim().isNotEmpty) {
      await act('/admin/boosts/$id/refund?note=${Uri.encodeQueryComponent(ref.text.trim())}',
          logAction: 'Recorded refund for boost #$id (${ref.text.trim()})');
    }
  }

  Future<void> resolveReport(int id) async {
    final category = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Resolve report'),
        content: const Text('Select the report category after reviewing it.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, 'other'), child: const Text('Other')),
          FilledButton(onPressed: () => Navigator.pop(c, 'fraud'), child: const Text('Fraud')),
        ],
      ),
    );
    if (category != null && mounted) await act('/admin/reports/$id/resolve?category=$category');
  }

  Future<void> _addAccountDialog() async {
    final u = TextEditingController();
    final phone = TextEditingController(text: '+260');
    final area = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Add account'),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: u, decoration: const InputDecoration(labelText: 'Username')),
              const SizedBox(height: 10),
              TextField(controller: phone, decoration: const InputDecoration(labelText: 'Phone (+260...)')),
              const SizedBox(height: 10),
              TextField(controller: area, decoration: const InputDecoration(labelText: 'Area')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Create')),
        ],
      ),
    );
    if (ok == true && u.text.trim().isNotEmpty && mounted) {
      setState(() {
        users.insert(0, {
          'id': users.length + 100,
          'username': u.text.trim(),
          'phone': phone.text.trim(),
          'location': area.text.trim().isEmpty ? 'Lusaka' : area.text.trim(),
          'suspended': false,
          'verified': false,
        });
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Added @${u.text.trim()}')));
    }
  }

  Future<void> _exportCsv(String title, List<List<String>> rows) async {
    final csv = rows.map((r) => r.map((c) => '"${c.replaceAll('"', '""')}"').join(',')).join('\n');
    await Clipboard.setData(ClipboardData(text: csv));
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('$title CSV Export'),
        content: SizedBox(
          width: 520,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Copied CSV to clipboard. Preview:', style: TextStyle(color: yellow, fontSize: 12)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                constraints: const BoxConstraints(maxHeight: 240),
                decoration: BoxDecoration(color: charcoal, borderRadius: BorderRadius.circular(12)),
                child: SingleChildScrollView(child: SelectableText(csv, style: const TextStyle(fontFamily: 'monospace', fontSize: 12))),
              ),
            ],
          ),
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Done'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (user?['is_admin'] != true) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin Dashboard')),
        body: const BuddyErrorState(message: 'Access denied. Only Buddy administrators can open this dashboard.'),
      );
    }

    final wide = MediaQuery.of(context).size.width >= 900;
    const destinations = [
      (Icons.dashboard_outlined, 'Overview'),
      (Icons.people_outline, 'Accounts'),
      (Icons.verified_user_outlined, 'Verification'),
      (Icons.rate_review_outlined, 'Listing Review'),
      (Icons.payments_outlined, 'Payments'),
      (Icons.fact_check_outlined, 'Reports & Audit'),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Logo(30),
            const SizedBox(width: 10),
            const Text('Buddy Admin Console', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(width: 10),
            Chip(label: Text('@${user!['username']}')),
          ],
        ),
        actions: [
          IconButton(tooltip: 'Refresh data', icon: const Icon(Icons.refresh), onPressed: load),
        ],
      ),
      body: loading
          ? const BuddyLoadingState(message: 'Loading admin console...')
          : error != null
              ? BuddyErrorState(message: error!, onRetry: load)
              : Row(
                  children: [
                    if (wide)
                      NavigationRail(
                        extended: MediaQuery.of(context).size.width >= 1150,
                        selectedIndex: section,
                        onDestinationSelected: (i) => setState(() => section = i),
                        backgroundColor: softDark,
                        indicatorColor: yellow,
                        selectedIconTheme: const IconThemeData(color: charcoal),
                        destinations: [
                          for (final d in destinations)
                            NavigationRailDestination(icon: Icon(d.$1), label: Text(d.$2)),
                        ],
                      ),
                    Expanded(
                      child: switch (section) {
                        0 => _overviewTab(),
                        1 => _accountsTab(),
                        2 => const ReviewQueue(mode: 'ids'),
                        3 => const ReviewQueue(mode: 'listings'),
                        4 => _paymentsTab(),
                        _ => _reportsAuditTab(),
                      },
                    ),
                  ],
                ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: section,
              onDestinationSelected: (i) => setState(() => section = i),
              destinations: [
                for (final d in destinations) NavigationDestination(icon: Icon(d.$1), label: d.$2),
              ],
            ),
    );
  }

  Widget _kpiCard(String label, String value, IconData icon, Color accent, {VoidCallback? onTap}) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: 210,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: softDark,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: accent, size: 22),
                  const Spacer(),
                  if (onTap != null) const Icon(Icons.arrow_outward, size: 16, color: Colors.white38),
                ],
              ),
              const SizedBox(height: 12),
              Text(value, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(label, style: const TextStyle(color: Colors.white60, fontSize: 13)),
            ],
          ),
        ),
      );

  Widget _overviewTab() {
    final pendingIds = (queue['ids'] as List? ?? []).length;
    final pendingListings = (queue['listings'] as List? ?? []).length;
    final boostIncome = double.tryParse('${stats['boost_income_net']}') ?? 0;
    final pendingBoosts = boosts.where((b) => b['status'] == 'pending').length;
    final activeSellers = stats['active_sellers'] ?? 0;
    final areas = stats['listings_by_area'] as List? ?? [];
    final ratings = stats['ratings'] as Map? ?? {};

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text('Platform Overview', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            _kpiCard('Sign-ups', '${stats['signups'] ?? 0}', Icons.people, yellow, onTap: () => setState(() => section = 1)),
            _kpiCard('Active Sellers', '$activeSellers', Icons.store, Colors.blueAccent, onTap: () => setState(() => section = 1)),
            _kpiCard('Pending ID Checks', '$pendingIds', Icons.badge_outlined, Colors.orangeAccent, onTap: () => setState(() => section = 2)),
            _kpiCard('Pending Listings', '$pendingListings', Icons.inventory_2_outlined, Colors.purpleAccent, onTap: () => setState(() => section = 3)),
            _kpiCard('Net Boost Income', 'K${boostIncome.toStringAsFixed(2)}', Icons.payments, Colors.greenAccent, onTap: () => setState(() => section = 4)),
            _kpiCard('Boost Refunds', 'K${stats['boost_refunds'] ?? '0'}', Icons.currency_exchange, Colors.orangeAccent, onTap: () => setState(() => section = 4)),
            _kpiCard('Sold Listings', '${stats['sold_listings'] ?? 0}', Icons.sell, yellow),
            _kpiCard('Fraud Reports Classified', '${stats['classified_fraud_reports'] ?? 0}', Icons.flag, Colors.orangeAccent,
                onTap: () => setState(() => section = 5)),
            _kpiCard('Pending Boosts', '$pendingBoosts', Icons.hourglass_top, yellow, onTap: () => setState(() => section = 4)),
          ],
        ),
        const SizedBox(height: 28),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Listings by area', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const Text('Published listings, including sold and hidden items'),
                for (final area in areas) ListTile(title: Text('${area['area']}'), trailing: Text('${area['count']}')),
                const Text('Sales ratings', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                for (var stars = 5; stars >= 1; stars--)
                  ListTile(title: Text('$stars stars'), trailing: Text('${ratings['$stars'] ?? 0}')),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Moderation & Operations Health', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 14),
                _progressRow('Open Reports', reports.where((r) => r['status'] == 'open').length, reports.length.clamp(1, 999), Colors.redAccent),
                const SizedBox(height: 10),
                _progressRow('Suspended Accounts', users.where((u) => u['suspended'] == true).length, users.length.clamp(1, 999), Colors.orangeAccent),
                const SizedBox(height: 10),
                _progressRow('Approved Boosts', boosts.where((b) => b['status'] == 'active').length, boosts.length.clamp(1, 999), Colors.greenAccent),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _progressRow(String label, int count, int total, Color color) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
              const Spacer(),
              Text('$count / $total', style: const TextStyle(color: Colors.white70)),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: (count / total).clamp(0.0, 1.0),
            backgroundColor: charcoal,
            color: color,
            minHeight: 8,
            borderRadius: BorderRadius.circular(8),
          ),
        ],
      );

  Widget _accountsTab() {
    final filtered = users.where((u) {
      final q = accountQuery.toLowerCase();
      final matchesQuery = q.isEmpty ||
          u['username'].toString().toLowerCase().contains(q) ||
          (u['phone'] ?? '').toString().toLowerCase().contains(q) ||
          (u['location'] ?? '').toString().toLowerCase().contains(q);
      final matchesFilter = accountFilter == 'All' ||
          (accountFilter == 'Suspended' && u['suspended'] == true) ||
          (accountFilter == 'Active' && u['suspended'] != true);
      return matchesQuery && matchesFilter;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(hintText: 'Search username, phone, or area...', prefixIcon: Icon(Icons.search)),
                onChanged: (v) => setState(() => accountQuery = v),
              ),
            ),
            const SizedBox(width: 12),
            DropdownButton<String>(
              value: accountFilter,
              items: [for (final f in ['All', 'Active', 'Suspended']) DropdownMenuItem(value: f, child: Text(f))],
              onChanged: (v) => setState(() => accountFilter = v!),
            ),
            const SizedBox(width: 12),
            FilledButton.icon(onPressed: _addAccountDialog, icon: const Icon(Icons.person_add), label: const Text('Add user')),
          ],
        ),
        const SizedBox(height: 16),
        if (filtered.isEmpty)
          const BuddyEmptyState(icon: Icons.person_search, title: 'No matching accounts')
        else
          Card(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Username')),
                  DataColumn(label: Text('Phone')),
                  DataColumn(label: Text('Area')),
                  DataColumn(label: Text('Status')),
                  DataColumn(label: Text('Actions')),
                ],
                rows: [
                  for (final u in filtered)
                    DataRow(cells: [
                      DataCell(Text('@${u['username']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                      DataCell(Text('${u['phone'] ?? '+260 ---'}')),
                      DataCell(Text('${u['location'] ?? '-'}')),
                      DataCell(
                        Chip(
                          label: Text(u['suspended'] == true ? 'Suspended' : 'Active'),
                          backgroundColor: u['suspended'] == true ? Colors.redAccent.withValues(alpha: 0.2) : Colors.green.withValues(alpha: 0.2),
                        ),
                      ),
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: () => act('/admin/users/${u['id']}/suspend',
                                  logAction: '${u['suspended'] == true ? 'Unsuspended' : 'Suspended'} @${u['username']}'),
                              child: Text(u['suspended'] == true ? 'Unsuspend' : 'Suspend'),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                              onPressed: () async {
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (c) => AlertDialog(
                                    title: Text('Delete @${u['username']}?'),
                                    content: const Text('This removes the account from the active directory.'),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                                      FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
                                    ],
                                  ),
                                );
                                if (ok == true && mounted) {
                                  setState(() => users.removeWhere((x) => x['id'] == u['id']));
                                }
                              },
                              child: const Text('Delete'),
                            ),
                          ],
                        ),
                      ),
                    ]),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _paymentsTab() {
    final filtered = boosts.where((b) => boostFilter == 'All' || b['status'] == boostFilter).toList();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            const Text('Boost Payments', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const Spacer(),
            Wrap(
              spacing: 8,
              children: [
                for (final f in ['All', 'pending', 'active', 'refunded'])
                  ChoiceChip(
                    label: Text(f.toUpperCase()),
                    selected: boostFilter == f,
                    selectedColor: yellow,
                    labelStyle: TextStyle(color: boostFilter == f ? charcoal : Colors.white),
                    onSelected: (_) => setState(() => boostFilter = f),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (filtered.isEmpty)
          const BuddyEmptyState(icon: Icons.payments_outlined, title: 'No boost payments in this filter')
        else
          Card(
            child: Column(
              children: [
                for (final b in filtered)
                  ListTile(
                    leading: const Icon(Icons.bolt, color: yellow),
                    title: Text('K${b['amount']} • Ref: ${b['reference']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('Status: ${b['status']}${b['ends'] == null ? '' : '\nEnds: ${b['ends']}'}'
                        '${(b['events'] as List? ?? []).map((e) => '\n${e['action']}: K${e['amount']} · ${e['reference']} · ${e['created_at']}').join()}'),
                    trailing: Wrap(
                      spacing: 8,
                      children: [
                        if (b['status'] == 'pending')
                          FilledButton(
                            onPressed: () => act('/admin/boosts/${b['id']}/approve', logAction: 'Approved boost #${b['id']}'),
                            child: const Text('Approve'),
                          ),
                        if (b['status'] != 'refunded')
                          OutlinedButton(onPressed: () => refund(b['id']), child: const Text('Refund')),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _reportsAuditTab() {
    final filteredAudit = auditLogs.where((a) {
      final q = auditQuery.toLowerCase();
      final date = DateTime.tryParse('${a['created_at']}');
      final now = DateTime.now();
      final inRange = auditRange == 'All' || (date != null && switch (auditRange) {
        'Today' => date.year == now.year && date.month == now.month && date.day == now.day,
        '7d' => date.isAfter(now.subtract(const Duration(days: 7))),
        '30d' => date.isAfter(now.subtract(const Duration(days: 30))),
        _ => true,
      });
      return inRange && (q.isEmpty ||
          a['action'].toString().toLowerCase().contains(q) ||
          a['admin'].toString().toLowerCase().contains(q));
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            const Text('Reports Queue', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const Spacer(),
            OutlinedButton.icon(
              icon: const Icon(Icons.download),
              label: const Text('Export Reports CSV'),
              onPressed: () => _exportCsv('Reports', [
                ['ID', 'Kind', 'Target', 'Reporter', 'Reason', 'Status', 'Created'],
                for (final r in reports)
                  [
                    '${r['id']}',
                    '${r['kind']}',
                    '${r['target']}',
                    '${r['reporter']}',
                    '${r['reason']}',
                    '${r['status']}',
                    '${r['created_at']}',
                  ],
              ]),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Card(
          child: Column(
            children: [
              for (final r in reports)
                ListTile(
                  leading: Icon(r['status'] == 'open' ? Icons.flag : Icons.check_circle,
                      color: r['status'] == 'open' ? Colors.redAccent : Colors.greenAccent),
                  title: Text('${r['target']} (${r['kind']})', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${r['reason']} • by @${r['reporter']} • ${r['created_at']}'),
                  trailing: r['status'] == 'open'
                      ? TextButton(
                          onPressed: () => resolveReport(r['id'] as int),
                          child: const Text('Mark resolved'),
                        )
                      : const Text('Resolved', style: TextStyle(color: Colors.greenAccent)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            const Text('Audit Log', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const Spacer(),
            DropdownButton<String>(
              value: auditRange,
              items: [for (final d in ['All', 'Today', '7d', '30d']) DropdownMenuItem(value: d, child: Text('Filter: $d'))],
              onChanged: (v) => setState(() => auditRange = v!),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.download),
              label: const Text('Export Audit CSV'),
              onPressed: () => _exportCsv('Audit Log', [
                ['ID', 'Admin', 'Action', 'Category', 'Timestamp'],
                for (final a in filteredAudit)
                  ['${a['id']}', '${a['admin']}', '${a['action']}', '${a['category']}', '${a['created_at']}'],
              ]),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          decoration: const InputDecoration(hintText: 'Filter audit actions or admin...', prefixIcon: Icon(Icons.search)),
          onChanged: (v) => setState(() => auditQuery = v),
        ),
        const SizedBox(height: 10),
        Card(
          child: Column(
            children: [
              for (final a in filteredAudit)
                ListTile(
                  leading: const Icon(Icons.history, color: yellow),
                  title: Text(a['action'] ?? ''),
                  subtitle: Text('By @${a['admin']} • ${a['category']}'),
                  trailing: Text(a['created_at'] ?? '', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
