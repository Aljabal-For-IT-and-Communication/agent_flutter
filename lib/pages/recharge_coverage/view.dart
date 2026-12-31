import 'dart:async';
import 'dart:ui' as ui;

import 'package:app/common/apis/recharge_coverage.dart';
import 'package:app/common/utils/date.dart';
import 'package:app/common/utils/lyd.dart';
import 'package:app/common/values/colors.dart';
import 'package:app/common/widgets/form_scroll_view.dart';
import 'package:app/global.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'pending_recharge.dart';

part 'widgets.dart';

class RechargeCoveragePage extends StatelessWidget {
  const RechargeCoveragePage({super.key});

  @override
  Widget build(BuildContext context) {
    return _CoverageList<List<CoverageAgent>>(
      title: 'Recharge coverage'.tr(),
      load: RechargeCoverageApi.agents,
      rows: (_, agents) => agents.isEmpty
          ? [
              _CoverageMessage(
                icon: Icons.people_outline,
                text: 'No agents available for recharge coverage'.tr(),
              ),
            ]
          : [
              _CoverageSectionTitle('Sub Agent List'.tr()),
              for (final agent in agents)
                _CoverageRow(
                  leading: const _CoverageIcon(icon: Icons.person_outline),
                  title: agent.name,
                  onTap: () =>
                      _open(context, _CoveragePointsPage(agent: agent)),
                ),
            ],
    );
  }
}

class _CoveragePointsPage extends StatelessWidget {
  const _CoveragePointsPage({required this.agent});

  final CoverageAgent agent;

  @override
  Widget build(BuildContext context) {
    return _CoverageList<CoverageSalePointList>(
      title: 'Sale Points List'.tr(),
      load: () => RechargeCoverageApi.salePoints(agent.id),
      rows: (refresh, result) => [
        _CoverageSectionTitle(result.childName),
        if (result.points.isEmpty)
          _CoverageMessage(
            icon: Icons.storefront_outlined,
            text: 'No sale points available'.tr(),
          ),
        for (final point in result.points)
          _CoverageRow(
            leading: const _CoverageIcon(asset: _storeAsset),
            title: point.name,
            details: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Balances(
                  available: point.availableBalance,
                  owed: point.amountOwed,
                  compact: true,
                ),
                if (!point.active)
                  _CoverageStatus('Inactive'.tr(), _CoverageTone.warning),
              ],
            ),
            onTap: () async {
              await _open(context, _CoveragePointPage(pointId: point.id));
              if (context.mounted) await refresh();
            },
          ),
      ],
    );
  }
}

class _CoverageList<T> extends StatefulWidget {
  const _CoverageList(
      {required this.title, required this.load, required this.rows});

  final String title;
  final Future<T> Function() load;
  final Iterable<Widget> Function(Future<void> Function(), T) rows;

  @override
  State<_CoverageList<T>> createState() => _CoverageListState<T>();
}

class _CoverageListState<T> extends State<_CoverageList<T>> {
  late Future<T> _data = widget.load();

  Future<void> _refresh() async {
    final next = widget.load();
    setState(() {
      _data = next;
    });
    try {
      await next;
    } catch (_) {
      // FutureBuilder displays the error and exposes Retry.
    }
  }

  @override
  Widget build(BuildContext context) {
    return _CoverageScaffold(
      title: widget.title,
      refresh: _refresh,
      children: [
        FutureBuilder<T>(
          future: _data,
          builder: (_, snapshot) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (snapshot.connectionState != ConnectionState.done)
                const _CoverageProgress()
              else if (snapshot.hasError)
                _LoadError(error: snapshot.error, retry: _refresh)
              else
                ...widget.rows(_refresh, snapshot.data as T),
            ],
          ),
        ),
      ],
    );
  }
}

class _CoveragePointPage extends StatefulWidget {
  const _CoveragePointPage({required this.pointId});

  final int pointId;

  @override
  State<_CoveragePointPage> createState() => _CoveragePointPageState();
}

class _CoveragePointPageState extends State<_CoveragePointPage> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  late final int? _actorId = Global.storageService.getUserProfile().id;
  late Future<CoverageSalePointDetail> _detail =
      RechargeCoverageApi.detail(widget.pointId);
  PendingCoverageRecharge? _pending;
  CoverageReceipt? _receipt;
  bool _busy = false;
  bool _confirming = false;
  bool _restored = false;
  bool _canRetry = false;
  String? _operationError;

  @override
  void initState() {
    super.initState();
    unawaited(_restore());
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    try {
      final actor = _actorId;
      if (actor == null || actor <= 0) {
        if (mounted) {
          setState(() => _operationError = 'Sign in again to recharge'.tr());
        }
        return;
      }
      final request = await PendingCoverageRecharge.load(actor, widget.pointId);
      if (!mounted) return;
      if (request != null) {
        setState(() => _pending = request);
        await _resolve(request);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _operationError = 'Could not open saved recharge'.tr());
      }
      return;
    }
    if (mounted) setState(() => _restored = true);
  }

  Future<void> _refresh() async {
    final next = RechargeCoverageApi.detail(widget.pointId);
    setState(() {
      _detail = next;
    });
    try {
      await next;
    } catch (_) {
      // The balance section displays an explicit load error.
    }
  }

  Future<void> _confirm(CoverageSalePointDetail detail) async {
    if (_busy ||
        _confirming ||
        !_restored ||
        _pending != null ||
        !_form.currentState!.validate()) {
      return;
    }
    final amount = normalizeCoverageAmount(_amount.text)!;
    FocusScope.of(context).unfocus();
    _confirming = true;
    bool? confirmed;
    try {
      confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          elevation: 0,
          scrollable: true,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(children: [
            const _CoverageIcon(asset: _moneyAsset, tinted: true),
            const SizedBox(width: 12),
            Expanded(child: Text('Confirm recharge'.tr())),
          ]),
          content: DecoratedBox(
            decoration: const BoxDecoration(
              color: _coverageBlueTint,
              borderRadius: BorderRadius.all(Radius.circular(10)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text('Recharge {} for {} using {}’s quota?'.tr(args: [
                _money(amount),
                detail.point.name,
                detail.agentName,
              ])),
            ),
          ),
          actions: [
            TextButton(
                style: _coverageTextButtonStyle,
                onPressed: () => Navigator.pop(context),
                child: Text('Cancel'.tr())),
            FilledButton(
                style: _rechargeButtonStyle,
                onPressed: () => Navigator.pop(context, true),
                child: Text('Confirm'.tr())),
          ],
        ),
      );
    } finally {
      _confirming = false;
    }
    if (!mounted || confirmed != true || _busy) return;
    final actor = _actorId;
    if (actor == null) return;
    setState(() {
      _busy = true;
      _receipt = null;
      _operationError = null;
    });
    // Save the reference before sending money. An interrupted request can then
    // be checked on the next visit without generating a new reference.
    PendingCoverageRecharge request;
    try {
      request =
          await PendingCoverageRecharge.save(actor, widget.pointId, amount);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _operationError = 'Could not save recharge request'.tr();
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _pending = request;
      _busy = false;
    });
    await _resolve(request, submit: true);
  }

  Future<void> _resolve(PendingCoverageRecharge request,
      {bool submit = false}) async {
    if (_busy) return;
    if (Global.storageService.getUserProfile().id != _actorId) {
      setState(() => _operationError = 'Sign in again to recharge'.tr());
      return;
    }
    setState(() {
      _busy = true;
      _canRetry = false;
      _operationError = null;
    });
    try {
      CoverageReceipt result;
      String? rejectionMessage;
      if (submit) {
        try {
          result = await RechargeCoverageApi.submit(
              widget.pointId, request.amount, request.reference);
        } catch (error) {
          if (error is RechargeCoverageException) {
            rejectionMessage = error.message;
          }
          if (Global.storageService.getUserProfile().id != _actorId) rethrow;
          // The write may have posted before its response was interrupted.
          result = await RechargeCoverageApi.status(request.reference);
        }
      } else {
        result = await RechargeCoverageApi.status(request.reference);
      }
      if (result.status == CoverageStatus.notFound) {
        if (mounted) {
          setState(() {
            _canRetry = true;
            _operationError = rejectionMessage?.tr();
          });
        }
        return;
      }
      if ((result.salePointId != null && result.salePointId != widget.pointId) ||
          lydUnits(result.amount) != lydUnits(request.amount)) {
        throw const FormatException('Delegated recharge mismatch');
      }
      await PendingCoverageRecharge.clear(
          _actorId!, widget.pointId, request.reference);
      if (!mounted) return;
      setState(() {
        _pending = null;
        _receipt = result;
        if (result.status == CoverageStatus.posted) _amount.clear();
      });
      await _refresh();
    } catch (_) {
      if (mounted) {
        setState(() => _operationError =
            'Recharge status is unavailable. Check again before sending another recharge.'
                .tr());
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _CoverageScaffold(
      title: 'Sale point recharge'.tr(),
      refresh: _refresh,
      children: [
        if (_receipt != null) _ReceiptSummary(receipt: _receipt!),
        if (_pending case final request?)
          _CoverageCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _CoverageStatusHeading(
                  title: (_busy
                          ? 'Checking recharge status'
                          : 'Recharge status unconfirmed')
                      .tr(),
                  icon: Icons.hourglass_top_rounded,
                  tone: _CoverageTone.warning,
                ),
                const SizedBox(height: 10),
                _CoverageAmount(request.amount),
                _Reference(reference: request.reference),
                if (_busy) const _CoverageProgress(),
                if (!_busy)
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    OutlinedButton(
                      style: _coverageOutlineStyle,
                      onPressed: () => _resolve(request),
                      child: Text('Check status'.tr()),
                    ),
                    if (_canRetry)
                      OutlinedButton(
                        style: _coverageOutlineStyle,
                        onPressed: () => _resolve(request, submit: true),
                        child: Text('Retry same recharge'.tr()),
                      ),
                  ]),
              ],
            ),
          ),
        if (_operationError != null)
          _CoverageMessage(
            icon: Icons.error_outline,
            tone: _CoverageTone.error,
            text: _operationError!,
            action: !_restored && _pending == null
                ? TextButton(
                    style: _coverageTextButtonStyle,
                    onPressed: _restore,
                    child: Text('Retry'.tr()),
                  )
                : null,
          ),
        FutureBuilder<CoverageSalePointDetail>(
          future: _detail,
          builder: (_, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const _CoverageProgress();
            }
            if (snapshot.hasError) {
              return _LoadError(error: snapshot.error, retry: _refresh);
            }
            final detail = snapshot.requireData;
            final point = detail.point;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _CoveragePointCard(detail: detail),
                if (detail.awaitingApproval.isNotEmpty) ...[
                  _CoverageSectionTitle('Pending approval'.tr()),
                  for (final recharge in detail.awaitingApproval)
                    _RechargeRow(recharge: recharge, pending: true),
                ],
                if (detail.canRecharge && point.active)
                  _CoverageCard(
                    color: AppColors.primaryBackground,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Form(
                          key: _form,
                          child: TextFormField(
                            controller: _amount,
                            enabled: _restored && _pending == null && !_busy,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            scrollPadding: const EdgeInsets.all(32),
                            decoration: _coverageAmountInput(),
                            validator: (value) => normalizeCoverageAmount(
                                        value ?? '') ==
                                    null
                                ? 'Enter a positive amount with up to two decimal places'
                                    .tr()
                                : null,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          style: _rechargeButtonStyle,
                          onPressed: _restored && _pending == null && !_busy
                              ? () => _confirm(detail)
                              : null,
                          icon: const Icon(Icons.bolt_outlined, size: 20),
                          label: Text('Recharge on behalf'.tr()),
                        ),
                      ],
                    ),
                  ),
                OutlinedButton.icon(
                  style: _coverageOutlineStyle,
                  onPressed: () =>
                      _open(context, _CoverageHistoryPage(pointId: point.id)),
                  icon: const Icon(Icons.receipt_long_outlined, size: 20),
                  label: Text('My coverage history'.tr()),
                ),
                const SizedBox(height: 16),
                _CoverageSectionTitle('Recent recharges'.tr()),
                if (detail.recent.isEmpty)
                  _CoverageMessage(
                    icon: Icons.history,
                    text: 'No recharges yet'.tr(),
                  ),
                for (final recharge in detail.recent)
                  _RechargeRow(recharge: recharge),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _CoverageHistoryPage extends StatefulWidget {
  const _CoverageHistoryPage({required this.pointId});

  final int pointId;

  @override
  State<_CoverageHistoryPage> createState() => _CoverageHistoryPageState();
}

class _CoverageHistoryPageState extends State<_CoverageHistoryPage> {
  List<CoverageReceipt> _items = [];
  bool _loading = false;
  bool _hasMore = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load(reset: true));
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) _items = [];
    });
    try {
      final page = await RechargeCoverageApi.history(widget.pointId,
          beforeId: _items.isEmpty ? null : _items.last.operationId);
      if (!mounted) return;
      setState(() {
        _items = [..._items, ...page];
        _hasMore = page.length == 20 && page.last.operationId != null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => _CoverageScaffold(
        title: 'My coverage history'.tr(),
        refresh: () => _load(reset: true),
        children: [
          for (final item in _items)
            _CoverageHistoryTile(key: ValueKey(item.reference), receipt: item),
          if (_loading) const _CoverageProgress(),
          if (_error != null) _LoadError(error: _error, retry: () => _load()),
          if (!_loading && _error == null && _items.isEmpty)
            _CoverageMessage(
                icon: Icons.history, text: 'No recharges yet'.tr()),
          if (!_loading && _error == null && _items.isNotEmpty && _hasMore)
            OutlinedButton(
                style: _coverageOutlineStyle,
                onPressed: () => _load(),
                child: Text('Load more'.tr())),
        ],
      );
}

String _formatDate(DateTime time) {
  final tripoli = libyaTime(time);
  return replaceArabicNumbers(
      DateFormat('yyyy-MM-dd HH:mm', 'en').format(tripoli));
}

String _money(String amount) => '{} LYD'.tr(args: [amount]);

Future<void> _open(BuildContext context, Widget page) async {
  await Navigator.of(context)
      .push<void>(MaterialPageRoute(builder: (_) => page));
}

Future<void> showCoverageReceipt(BuildContext context, String reference) =>
    _open(
      context,
      _CoverageList<CoverageReceipt>(
        title: 'Recharge receipt'.tr(),
        load: () => RechargeCoverageApi.status(reference),
        rows: (_, receipt) => [
          if (receipt.status == CoverageStatus.notFound)
            _CoverageMessage(
              icon: Icons.receipt_long_outlined,
              text: 'Recharge receipt unavailable'.tr(),
            )
          else
            _ReceiptSummary(receipt: receipt),
        ],
      ),
    );
