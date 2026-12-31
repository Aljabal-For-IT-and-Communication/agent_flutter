import 'package:crypto/crypto.dart';
import 'package:app/common/utils/date.dart';
import 'package:app/common/utils/lyd.dart';
import 'package:app/common/apis/collection_request.dart';
import 'package:app/common/entities/user.dart';
import 'package:app/common/utils/idempotency.dart';
import 'package:app/common/values/colors.dart';
import 'package:app/global.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

String normalizeCollectionAmount(String text) => normalizeLyd(text);

bool validCollectionAmount(String input, String max) {
  final text = normalizeCollectionAmount(input);
  // The manual input remains limited to two places. The server debt can now
  // have four, even when the agent is collecting an ordinary whole amount.
  if (!RegExp(r'^[0-9]{1,19}(\.[0-9]{1,2})?$').hasMatch(text)) return false;
  final amount = lydUnits(text)!;
  return amount > BigInt.zero && amount <= (lydUnits(max) ?? BigInt.zero);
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
  String? recoveredId;
  Map<String, dynamic>? recoveredFields;
  bool get automatic => bank && user.autoApproveBankCollection;
  DateTime get now => libyaClock();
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
    String? id;
    try {
      id = await Idempotency.pendingForAgent(CollectionApi.endpoint, user.id!);
    } catch (_) {
      if (mounted) {
        setState(() {
          error = 'Request storage unavailable';
          busy = false;
        });
      }
      return;
    }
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
      if (file.path == null ||
          file.size == 0 ||
          file.size > CollectionApi.maxReceipt) {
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

  bool get _sameAgent =>
      user.id != null && Global.storageService.getUserProfile().id == user.id;

  Future<void> showResult(Map<String, dynamic> response) async {
    if (!_sameAgent) throw StateError('Collection agent changed');
    final id = response['request_id'];
    final value = positiveLyd(response['amount']?.toString());
    if (id is! String ||
        id != reference ||
        value == null ||
        !const {'bank', 'cash'}.contains(response['method']) ||
        !const {'pending', 'processing', 'approved', 'rejected', 'reverted'}
            .contains(response['status'])) {
      throw const FormatException('Collection reference mismatch');
    }
    final fields =
        await Idempotency.pendingFields(CollectionApi.endpoint, user.id!, id);
    if (fields != null &&
        (fields['method'] != response['method'] ||
            lydUnits(fields['amount']) != lydUnits(value))) {
      throw const FormatException('Collection receipt mismatch');
    }
    if (!_sameAgent) throw StateError('Collection agent changed');
    // Even processing requests now have a saved server ID in Home and History.
    await Idempotency.clear(CollectionApi.endpoint, id);
    if (mounted && _sameAgent) {
      setState(() {
        recoveredId = null;
        recoveredFields = null;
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
      if (!_sameAgent) throw StateError('Collection agent changed');
      await showResult(await CollectionApi.status(reference!));
    } catch (e) {
      if (mounted && _sameAgent && e == 'collection_not_found') {
        // A transaction can still be committing. Keep its original transfer
        // time and amount so an explicit retry matches after a restart.
        try {
          final fields = await Idempotency.pendingFields(
              CollectionApi.endpoint, user.id!, reference!);
          if (!mounted || !_sameAgent) return;
          if (fields != null) {
            recoveredId = reference;
            recoveredFields = fields;
            amount.text = fields['amount'] as String;
            transfer = fields['bank_transferred_at'] == null
                ? null
                : DateFormat('yyyy-MM-dd HH:mm:ss', 'en')
                    .parseStrict(fields['bank_transferred_at'], true);
            await chooseMethod(fields['method'] == 'bank');
            if (!mounted || !_sameAgent) return;
            final savedBank = int.tryParse(fields['bank_id']?.toString() ?? '');
            destination = banks?.any((b) => b['id'] == savedBank) == true
                ? savedBank
                : null;
          }
          reference = null;
        } catch (_) {
          if (mounted) setState(() => error = 'Request storage unavailable');
          return;
        }
      }
      if (mounted) {
        setState(() => error = e is String ? e : 'cr_unknown');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit() async {
    if (busy || !_sameAgent) return;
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
      final receipt = proof;
      final bytes = receipt == null
          ? null
          : await CollectionApi.readReceipt(receipt.path!);
      final exactAmount = fourPlaces(lydUnits(fields['amount'])!);
      final digest = bytes == null ? null : sha256.convert(bytes).toString();
      final prior = recoveredFields;
      final retry = prior != null &&
          prior['method'] == fields['method'] &&
          lydUnits(prior['amount']) == lydUnits(fields['amount']);
      // An optional cash receipt is still part of the original request. If
      // the file picker was reset by a restart, omitting it changes the ID.
      if (retry &&
          (prior['proof'] != null
              ? prior['proof'] != digest
              : prior['path'] != null
                  ? prior['size'] != bytes?.length
                  : digest != null)) {
        if (mounted) setState(() => error = 'cr_original_receipt');
        return;
      }
      if (retry &&
          (prior['bank_id'] != fields['bank_id'] ||
              prior['bank_transferred_at'] != fields['bank_transferred_at'])) {
        if (mounted) setState(() => error = 'collection_bank_invalid');
        return;
      }
      final attempt = await Idempotency.reserve(
          endpoint: CollectionApi.endpoint,
          expectedId: retry ? recoveredId : null,
          fingerprintData: {
            'agent': user.id,
            ...fields,
            // Manual input is already validated to two decimal places.
            'amount': exactAmount.substring(0, exactAmount.length - 2),
            if (digest != null) 'proof': digest,
          },
          previousFingerprint: retry
              ? prior
              : {
                  'agent': user.id,
                  ...fields,
                  'path': receipt?.path,
                  'size': receipt?.size
                });
      reference = attempt.id;
      if (!_sameAgent) throw StateError('Collection agent changed');
      if (attempt.retry) {
        try {
          await showResult(await CollectionApi.status(attempt.id));
          return;
        } catch (e) {
          if (e != 'collection_not_found') {
            throw StateError('Collection status unavailable');
          }
        }
      }
      if (!_sameAgent) throw StateError('Collection agent changed');
      final response =
          await CollectionApi.submit(attempt.id, fields, bytes, receipt?.name);
      await showResult(response);
    } catch (e) {
      if (e is String &&
          (e.startsWith('collection_') || e.startsWith('النظام المالي'))) {
        if (reference != null) {
          await Idempotency.clear(CollectionApi.endpoint, reference!);
        }
        if (recoveredId == reference) {
          recoveredId = null;
          recoveredFields = null;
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
          if (recoveredId != null)
            TextButton(
                onPressed: busy
                    ? null
                    : () {
                        reference = recoveredId;
                        checkStatus();
                      },
                child: Text('cr_refresh'.tr())),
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
                  "${timeFormated(row['created_at']?.toString()).split(' ').first} · ${'cr_${row['status']}'.tr()}"),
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
