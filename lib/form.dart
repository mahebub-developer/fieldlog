import 'package:flutter/material.dart';

class VisitForm extends StatefulWidget {
  final Future<void> Function(String, String, String) save;
  const VisitForm({super.key, required this.save});
  @override
  State<VisitForm> createState() => _VisitFormState();
}

class _VisitFormState extends State<VisitForm> {
  final shop = TextEditingController();
  final note = TextEditingController();
  String? outcome, warning;
  bool saving = false;
  @override
  void dispose() {
    shop.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (saving) return;
    if (shop.text.trim().isEmpty || outcome == null) {
      setState(() => warning = 'Enter a shop name and choose an outcome.');
      return;
    }
    setState(() {
      saving = true;
      warning = null;
    });
    try {
      await widget.save(shop.text.trim(), outcome!, note.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          warning = 'Could not save on this phone. Check storage and retry.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !saving,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Log a visit'),
          backgroundColor: Colors.transparent,
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: ListView(
                padding: const EdgeInsets.all(22),
                children: [
                  TextField(
                    controller: shop,
                    enabled: !saving,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Shop name',
                      prefixIcon: Icon(Icons.storefront_outlined),
                    ),
                  ),
                  const SizedBox(height: 26),
                  Text(
                    'Outcome',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final item in [
                        'Order placed',
                        'Follow up',
                        'No order',
                        'Shop closed',
                      ])
                        ChoiceChip(
                          label: Text(item),
                          selected: outcome == item,
                          onSelected: saving
                              ? null
                              : (_) => setState(() => outcome = item),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: note,
                    enabled: !saving,
                    minLines: 4,
                    maxLines: 8,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Note (optional)',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (warning != null)
                    Text(
                      warning!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  FilledButton(
                    onPressed: saving ? null : submit,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(56),
                    ),
                    child: Text(saving ? 'Saving…' : 'Save visit'),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Saved on this phone first. Sync retries automatically.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
