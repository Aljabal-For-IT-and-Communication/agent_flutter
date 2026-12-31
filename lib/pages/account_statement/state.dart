part of 'bloc.dart';

class AccountStatementState {
  const AccountStatementState({
    this.accountStatement,
    this.version = 0,
    this.owner,
    this.loading = false,
    this.failed = false,
    this.startDate = "",
    this.endDate = "",
    this.page = 0,
  });

  final String? startDate;
  final String? endDate;
  final int page;
  final int version;
  final int? owner;
  final bool loading;
  final bool failed;
  final AccountStatementData? accountStatement;

  AccountStatementState copyWith(
      {AccountStatementData? accountStatement,
      String? startDate,
      String? endDate,
      int? page}) {
    return AccountStatementState(
        version: version,
        owner: owner,
        loading: loading,
        failed: failed,
        accountStatement: accountStatement ?? this.accountStatement,
        startDate: startDate ?? this.startDate,
        endDate: endDate ?? this.endDate,
        page: page ?? this.page);
  }
}
