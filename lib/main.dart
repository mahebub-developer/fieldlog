import 'dart:async';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'store.dart';
import 'sync.dart';
import 'form.dart';

const pine = Color(0xff114b41);
const mint = Color(0xffc4f598);
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Fieldlog',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: pine, primary: pine),
        scaffoldBackgroundColor: const Color(0xfff5f6f1),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
        ),
      ),
      home: const Home(),
    ),
  );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  Store? store;
  late SyncQueue queue;
  List<Visit> rows = [];
  int waiting = 0;
  bool offline = false, fail = false, busy = false, error = false;
  late final Timer timer;
  late final AppLifecycleListener lifecycle;
  late final StreamSubscription<List<ConnectivityResult>> subscription;
  @override
  void initState() {
    super.initState();
    refresh();
    timer = Timer.periodic(const Duration(seconds: 15), (_) => refresh());
    lifecycle = AppLifecycleListener(onResume: refresh);
    subscription = Connectivity().onConnectivityChanged.listen(
      (_) => refresh(),
      onError: (_) => refresh(),
    );
  }

  @override
  void dispose() {
    timer.cancel();
    lifecycle.dispose();
    subscription.cancel();
    super.dispose();
  }

  // Local endpoint. A repeated request after a crash returns the same receipt.
  Future<void> upload(Visit v) async {
    if (offline || fail) throw Exception('Endpoint unavailable');
    await store!.db.insert('receipts', {
      'id': v['id'],
      'payload': jsonEncode(v),
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> read() async {
    final list = await store!.today(DateTime.now());
    final count = (await store!.pending()).length;
    if (mounted) {
      setState(() {
        rows = list;
        waiting = count;
        error = false;
      });
    }
  }

  bool rerun = false;
  Future<void> refresh() async {
    if (busy) {
      rerun = true;
      return;
    }
    if (!mounted) return;
    setState(() => busy = true);
    try {
      if (store == null) {
        final s = await Store.open();
        queue = SyncQueue(s.pending, upload, s.acknowledge);
        store = s;
      }
      await read();
      try {
        offline = (await Connectivity().checkConnectivity().timeout(
          const Duration(seconds: 3),
        )).contains(ConnectivityResult.none);
      } catch (_) {
        offline = true;
      }
      if (waiting > 0 && !offline) await queue.flush();
      await read();
    } catch (_) {
      error = true;
    } finally {
      if (mounted) {
        setState(() => busy = false);
        if (rerun) {
          rerun = false;
          refresh();
        }
      }
    }
  }

  Future<void> add() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => VisitForm(save: store!.save)),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Visit saved on this phone'),
          duration: Duration(seconds: 2),
        ),
      );
      refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final date = MaterialLocalizations.of(
      context,
    ).formatFullDate(DateTime.now());
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 18),
                  child: Row(
                    children: [
                      const Icon(Icons.route_rounded, color: pine, size: 30),
                      const SizedBox(width: 8),
                      const Text(
                        'Fieldlog',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: pine,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        offline ? 'Offline' : 'Online',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      IconButton(
                        tooltip: 'Retry sync',
                        onPressed: busy ? null : refresh,
                        icon: const Icon(Icons.sync),
                      ),
                      PopupMenuButton<bool>(
                        tooltip: 'Demo settings',
                        onSelected: (value) {
                          setState(() => fail = value);
                          refresh();
                        },
                        itemBuilder: (_) => [
                          CheckedPopupMenuItem(
                            value: !fail,
                            checked: fail,
                            child: const Text('Simulate sync failure'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: refresh,
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        Container(
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: pine,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                date,
                                style: const TextStyle(
                                  color: mint,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                "Today's visits  ${rows.length}",
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 29,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -1,
                                ),
                              ),
                              const Divider(color: Colors.white24, height: 32),
                              Row(
                                children: [
                                  Icon(
                                    waiting == 0
                                        ? Icons.cloud_done_outlined
                                        : Icons.cloud_upload_outlined,
                                    color: mint,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      error
                                          ? 'Could not load visits. Tap retry.'
                                          : store == null
                                          ? 'Opening local records…'
                                          : fail
                                          ? 'Demo failure on · $waiting pending'
                                          : waiting == 0
                                          ? (offline
                                                ? 'Offline · Saved locally'
                                                : 'All visits synced')
                                          : '$waiting pending · Retrying automatically',
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        if (rows.isEmpty && store != null && !error)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 44),
                            child: Column(
                              children: [
                                CircleAvatar(
                                  radius: 38,
                                  backgroundColor: Color(0xffdfebdf),
                                  child: Icon(
                                    Icons.storefront_outlined,
                                    size: 38,
                                    color: pine,
                                  ),
                                ),
                                SizedBox(height: 18),
                                Text(
                                  'No visits yet today',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 20,
                                  ),
                                ),
                                SizedBox(height: 6),
                                Text(
                                  'Log your first stop, even without signal.',
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        for (final v in rows) VisitCard(v),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: FilledButton.icon(
                    onPressed: store == null ? null : add,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(56),
                    ),
                    icon: const Icon(Icons.add),
                    label: const Text(
                      'Log a visit',
                      style: TextStyle(fontSize: 17),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class VisitCard extends StatelessWidget {
  final Visit visit;
  const VisitCard(this.visit, {super.key});
  @override
  Widget build(BuildContext context) {
    final synced = visit['synced'] == 1;
    final date = DateTime.fromMillisecondsSinceEpoch(visit['created'] as int);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xffe3e6de)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  visit['shop'] as String,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(TimeOfDay.fromDateTime(date).format(context)),
            ],
          ),
          if (visit['note'] != '')
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(visit['note'] as String),
            ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  visit['outcome'] as String,
                  style: const TextStyle(
                    color: pine,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: synced
                      ? const Color(0xffe0f6e4)
                      : const Color(0xffffedcb),
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.symmetric(
                  vertical: 5,
                  horizontal: 10,
                ),
                child: Text(
                  synced ? '✓ Synced' : '◷ Pending',
                  style: TextStyle(
                    color: synced ? pine : Colors.brown.shade800,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
