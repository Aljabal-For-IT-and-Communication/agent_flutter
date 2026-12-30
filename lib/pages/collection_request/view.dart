import 'package:app/common/apis/collection_request.dart';
import 'package:app/common/entities/user.dart';
import 'package:app/common/utils/idempotency.dart';
import 'package:app/common/values/colors.dart';
import 'package:app/global.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

String normalizeCollectionAmount(String text) {
  return text.trim().replaceAll('٫', '.').replaceAllMapped(
      RegExp('[٠-٩۰-۹]'), (m) => ((m[0]!.codeUnitAt(0)) % 16).toString());
}

bool validCollectionAmount(String input, String max) {
  BigInt? cents(String value) {
    if (!RegExp(r'^[0-9]{1,19}(\.[0-9]{1,2})?$').hasMatch(value)) return null;
    final parts = value.split('.');
    return BigInt.parse(
        parts.first + (parts.length == 1 ? '00' : parts.last.padRight(2, '0')));
  }

  final amount = cents(normalizeCollectionAmount(input));
  return amount != null &&
      amount > BigInt.zero &&
      amount <= (cents(max) ?? BigInt.zero);
}

class CollectionRequestPage extends StatefulWidget {
  const CollectionRequestPage({super.key});
  @override
  State<CollectionRequestPage> createState() => _CollectionRequestPageState();
}

class _CollectionRequestPageState extends State<CollectionRequestPage> {
  final amount = TextEditingController();
  late final UserItem user;
  bool initialized = false, busy = false, bank = false, loadingBanks = false;
  List<Map<String, dynamic>>? banks;
  int? destination;
  PlatformFile? proof;
  DateTime? transfer;
  String? error, reference;
  Map<String, dynamic>? result;
  bool get automatic => bank && user.autoApproveBankCollection;
  DateTime get now =>
      DateTime.now().toUtc().add(const Duration(hours: 2)); // Libya civil time
  String dateText(DateTime date) =>
      DateFormat('yyyy-MM-dd HH:mm:ss', 'en').format(date);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (initialized) return;
    initialized = true;
    user = Global.storageService.getUserProfile();
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is String && user.canRequestCollection) {
      reference = args;
      checkStatus();
    } else if (user.canRequestCollection && user.id != null) {
      recoverSubmission();
    }
  }

  Future<void> recoverSubmission() async {
    busy = true;
    final id =
        await Idempotency.pendingForAgent(CollectionApi.endpoint, user.id!);
    if (!mounted) return;
    setState(() {
      reference = id;
      busy = false;
    });
    if (id != null) await checkStatus();
  }

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  Future<void> chooseMethod(bool useBank) async {
    setState(() {
      bank = useBank;
      error = null;
    });
    if (!automatic || banks != null || loadingBanks) return;
    setState(() => loadingBanks = true);
    try {
      final options = await CollectionApi.banks();
      if (mounted) setState(() => banks = options);
    } catch (e) {
      if (mounted && automatic) setState(() => error = 'cr_failed');
    } finally {
      if (mounted) setState(() => loadingBanks = false);
    }
  }

  Future<void> pickDate() async {
    final initial = transfer ?? now;
    final day = await showDatePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: now,
        initialDate: initial);
    if (!mounted || day == null) return;
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (!mounted || time == null) return;
    final date =
        DateTime.utc(day.year, day.month, day.day, time.hour, time.minute);
    setState(() {
      if (date.isAfter(now)) {
        error = 'collection_bank_invalid';
        return;
      }
      transfer = date;
      error = null;
    });
  }

  Future<void> selectProof() async {
    try {
      final picked = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['png', 'jpg', 'jpeg', 'pdf']);
      if (picked == null || !mounted) return;
      final file = picked.files.single;
      if (file.path == null || file.size == 0 || file.size > 5 * 1024 * 1024) {
        throw 'collection_proof_invalid';
      }
      setState(() {
        proof = file;
        error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          proof = null;
          error = 'collection_proof_invalid';
        });
      }
    }
  }

  Future<void> showResult(Map<String, dynamic> response) async {
    // Even processing requests now have a saved server ID in Home and History.
    await Idempotency.clear(CollectionApi.endpoint, response['request_id']);
    if (mounted) {
      setState(() {
        result = response;
        error = null;
      });
    }
  }

  Future<void> checkStatus() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await showResult(await CollectionApi.status(reference!));
    } catch (e) {
      if (mounted) {
        setState(() {
          if (e == 'collection_not_found') {
            reference = null;
          }
          error = e is String ? e : 'cr_unknown';
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit() async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    if (!validCollectionAmount(amount.text, user.balance ?? '0')) {
      setState(() => error = 'collection_debt_limit');
      return;
    }
    if (bank && proof == null) {
      setState(() => error = 'collection_proof_invalid');
      return;
    }
    if (automatic && destination == null) {
      setState(() => error = 'collection_bank_invalid');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    if (automatic) transfer ??= now;
    final fields = {
      'method': bank ? 'bank' : 'cash',
      'amount': normalizeCollectionAmount(amount.text),
      if (automatic) 'bank_id': destination.toString(),
      if (automatic) 'bank_transferred_at': dateText(transfer!),
    };
    try {
      reference = await Idempotency.getOrCreate(
          endpoint: CollectionApi.endpoint,
          fingerprintData: {
            'agent': user.id,
            ...fields,
            'path': proof?.path,
            'size': proof?.size
          });
      final response = await CollectionApi.submit(reference!, fields, proof);
      await showResult(response);
    } catch (e) {
      if (e is String && e.startsWith('collection_')) {
        if (reference != null) {
          await Idempotency.clear(CollectionApi.endpoint, reference!);
        }
        reference = null;
        if (mounted) setState(() => error = e);
      } else if (mounted) {
        setState(() => error = 'cr_unknown');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> history() async {
    final id = await Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => const _History()));
    if (id != null && mounted) {
      setState(() {
        reference = id;
        result = null;
      });
      await checkStatus();
    }
  }

  Widget button(String label, VoidCallback tap) => FilledButton(
      style: FilledButton.styleFrom(
          backgroundColor: AppColors.primaryElement,
          minimumSize: const Size.fromHeight(50)),
      onPressed: busy ? null : tap,
      child: Text(label.tr()));

  @override
  Widget build(BuildContext context) {
    final current = result;
    final reason = current?['reason'];
    return Scaffold(
      appBar: AppBar(title: Text('cr_title'.tr()), actions: [
        if (user.canRequestCollection)
          IconButton(
              onPressed: busy ? null : history,
              tooltip: 'cr_history'.tr(),
              icon: const Icon(Icons.history)),
      ]),
      body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(18), children: [
        if (!user.canRequestCollection)
          Text('collection_denied'.tr())
        else if (reference != null) ...[
          if (current != null) ...[
            Icon(
                current['status'] == 'approved'
                    ? Icons.check_circle_outline
                    : Icons.receipt_long_outlined,
                size: 58,
                color: AppColors.primaryElement),
            const SizedBox(height: 16),
            Text('cr_${current['status']}'.tr(),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Text(
                '#${current['id']} · ${'cr_${current['method']}'.tr()} · ${current['amount']} LYD',
                textAlign: TextAlign.center),
            if (reason != null)
              Text(
                  ['ineligible', 'debt_limit'].contains(reason)
                      ? 'collection_$reason'.tr()
                      : reason.toString(),
                  textAlign: TextAlign.center),
          ],
          const SizedBox(height: 22),
          if (current == null ||
              ['pending', 'processing'].contains(current['status']))
            button('cr_refresh', checkStatus),
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('cr_back'.tr())),
        ] else ...[
          Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: AppColors.primaryBackgroundItem,
                  borderRadius: BorderRadius.circular(12)),
              child: Wrap(alignment: WrapAlignment.spaceBetween, children: [
                Text('cr_debt'.tr()),
                Text('${user.balance} LYD',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 18))
              ])),
          const SizedBox(height: 18),
          TextField(
              controller: amount,
              enabled: !busy,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                  labelText: 'cr_amount'.tr(),
                  border: const OutlineInputBorder())),
          const SizedBox(height: 18),
          Text('cr_method'.tr()),
          const SizedBox(height: 6),
          SegmentedButton<bool>(segments: [
            ButtonSegment(value: false, label: Text('cr_cash'.tr())),
            ButtonSegment(value: true, label: Text('cr_bank'.tr()))
          ], selected: {
            bank
          }, onSelectionChanged: busy ? null : (v) => chooseMethod(v.first)),
          const SizedBox(height: 18),
          if (automatic) ...[
            if (loadingBanks)
              const LinearProgressIndicator()
            else if (banks == null || banks!.isEmpty)
              OutlinedButton(
                  onPressed: () {
                    banks = null;
                    chooseMethod(true);
                  },
                  child: Text('cr_retry'.tr()))
            else
              DropdownButtonFormField<int>(
                  isExpanded: true,
                  initialValue: destination,
                  decoration: InputDecoration(
                      labelText: 'cr_destination'.tr(),
                      border: const OutlineInputBorder()),
                  items: banks!
                      .map((b) => DropdownMenuItem<int>(
                          value: b['id'],
                          child:
                              Text(b['name'], overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: busy
                      ? null
                      : (value) => setState(() => destination = value)),
            ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: busy ? null : pickDate,
                leading: const Icon(Icons.event),
                title: Text('cr_date'.tr()),
                subtitle: Text(dateText(transfer ?? now))),
          ],
          OutlinedButton.icon(
              onPressed: busy ? null : selectProof,
              icon: const Icon(Icons.attach_file),
              label: Text(
                  proof?.name ?? (bank ? 'cr_file' : 'cr_optional').tr(),
                  overflow: TextOverflow.ellipsis)),
          if (proof != null)
            IconButton(
                onPressed: busy ? null : () => setState(() => proof = null),
                icon: const Icon(Icons.delete_outline)),
          Text('cr_limit'.tr(), style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 18),
          Text((automatic ? 'cr_auto' : 'cr_review').tr()),
          const SizedBox(height: 20),
          button('cr_submit', submit),
        ],
        if (busy) const LinearProgressIndicator(),
        if (error != null)
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(error!.tr(),
                  style:
                      TextStyle(color: Theme.of(context).colorScheme.error))),
      ])),
    );
  }
}

class _History extends StatefulWidget {
  const _History();
  @override
  State<_History> createState() => _HistoryState();
}

class _HistoryState extends State<_History> {
  final rows = <Map<String, dynamic>>[];
  bool loading = false, more = true, failed = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final next =
          await CollectionApi.history(rows.isEmpty ? null : rows.last['id']);
      if (mounted) {
        setState(() {
          rows.addAll(next);
          more = next.length == 25;
        });
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text('cr_history'.tr())),
      body: SafeArea(
          child: ListView(children: [
        for (final row in rows)
          ListTile(
              title: Text(
                  "#${row['id']} · ${'cr_${row['method']}'.tr()} · ${row['amount']} LYD"),
              subtitle: Text(
                  "${row['created_at'].toString().split('T').first} · ${'cr_${row['status']}'.tr()}"),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(context, row['request_id'])),
        if (!more && rows.isEmpty) Center(child: Text('cr_empty'.tr())),
        if (loading)
          const LinearProgressIndicator()
        else if (more)
          TextButton(
              onPressed: load,
              child: Text((failed ? 'cr_retry' : 'cr_more').tr())),
      ])));
}
