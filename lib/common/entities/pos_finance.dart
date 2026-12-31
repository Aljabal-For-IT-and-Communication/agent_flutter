import 'package:app/common/utils/lyd.dart';

/// The agent receives only financial aggregates. Do not persist or drill into
/// order details, products, serials or other POS-only data.
class RechargeFunding {
  RechargeFunding.fromJson(Map<String, dynamic> row)
      : id = row['recharge_record_id'] as int,
        fundedAt = row['funded_at'] as String,
        source = row['source_type'] as String?,
        original = _required(row, 'original_amount'),
        sold = _required(row, 'sold'),
        retracked = _required(row, 'retracked'),
        remaining = _required(row, 'remaining'),
        earned = _required(row, 'earned_profit'),
        rate = readLyd(row['effective_rate']),
        credit = _required(row, 'credit_remaining'),
        profitBucket = _required(row, 'wallet_profit_remaining'),
        refundBucket = _required(row, 'wallet_refund_remaining'),
        giftBucket = _required(row, 'wallet_gift_remaining'),
        reversed = readLyd(row['reversed']),
        recovered = readLyd(row['recovered']),
        restored = readLyd(row['restored_profit']),
        deficit = readLyd(row['deficit_settled']),
        gross = readLyd(row['custom_gross']),
        net = readLyd(row['custom_net']) {
    if (id <= 0 || DateTime.tryParse(fundedAt) == null) {
      throw const FormatException('Invalid recharge reference');
    }
  }

  final int id;
  final String fundedAt, original, sold, retracked, remaining, earned;
  final String credit, profitBucket, refundBucket, giftBucket;
  final String? source,
      rate,
      reversed,
      recovered,
      restored,
      deficit,
      gross,
      net;

  static RechargeFunding? fromRecord(Map<String, dynamic> row) {
    if (row['funding'] == null) return null;
    final funding = RechargeFunding.fromJson(row['funding']);
    if (row['id'] != funding.id) {
      throw const FormatException('Recharge record mismatch');
    }
    return funding;
  }
}

String _required(Map<String, dynamic> row, String key) =>
    readLyd(row[key]) ?? (throw FormatException('Missing amount: $key'));

void verifyPoint(Map<String, dynamic> row, int id) {
  if (id <= 0 || row['sale_point_id'] != id) {
    throw const FormatException('Sale point mismatch');
  }
}

class RechargeProfitPage {
  RechargeProfitPage.fromJson(Map<String, dynamic> data, int expectedId)
      : cutoverAt = data['cutover_at'] as String?,
        rows = (data['list'] as List)
            .map((row) => RechargeFunding.fromJson(row as Map<String, dynamic>))
            .toList(growable: false),
        hasMore = data['has_more'] as bool {
    verifyPoint(data, expectedId);
    if (data['pos_profit_on_sale'] == false) {
      throw const FormatException('Recharge profits no longer enabled');
    }
  }
  final String? cutoverAt;
  final List<RechargeFunding> rows;
  final bool hasMore;
}

class RetrackLimit {
  RetrackLimit.fromJson(Map<String, dynamic> data, int expectedId)
      : pointId = expectedId,
        maximum = _required(data, 'maximum_retrack'),
        eligibleCredit = _required(data, 'eligible_credit'),
        eligibleWallet = _required(data, 'eligible_wallet'),
        credit = _required(data, 'credit'),
        debt = _required(data, 'debt'),
        wallet = readLyd(data['wallet']) {
    verifyPoint(data, expectedId);
  }

  final int pointId;
  final String maximum, eligibleCredit, eligibleWallet, credit, debt;
  final String? wallet;

  static RetrackLimit? whenEnabled(Object? data, int expectedId) =>
      data is Map<String, dynamic> && data['pos_profit_on_sale'] == true
          ? RetrackLimit.fromJson(data, expectedId)
          : null;
}

class TransferBalanceResult {
  TransferBalanceResult.fromJson(Map<String, dynamic> response, int pointId)
      : code = response['code'] as int,
        msg = response['msg'] as String?,
        limit = RetrackLimit.whenEnabled(response['data'], pointId);

  final int code;
  final String? msg;
  final RetrackLimit? limit;
}

class WalletSources {
  WalletSources.fromJson(Map<String, dynamic> data)
      : recharge = _required(data, 'recharge'),
        earned = _required(data, 'earned_profit'),
        legacy = _required(data, 'legacy'),
        gifts = _required(data, 'gift'),
        other = _required(data, 'other'),
        deficitProfit = readLyd(data['deficit_profit']),
        deficitGift = readLyd(data['deficit_gift']),
        deficitRefund = readLyd(data['deficit_refund']);

  final String recharge, earned, legacy, gifts, other;
  final String? deficitProfit, deficitGift, deficitRefund;
}
