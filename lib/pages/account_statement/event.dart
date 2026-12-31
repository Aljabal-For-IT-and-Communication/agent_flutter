part of 'bloc.dart';

abstract class AccountStatementEvent {
  const AccountStatementEvent();
}

class AccountStatementChanged extends AccountStatementEvent {
  const AccountStatementChanged(this.version, this.owner,
      {this.accountStatement, this.loading = false, this.reset = false});

  final int version;
  final int? owner;
  final AccountStatementData? accountStatement;
  final bool loading;
  final bool reset;
}

class PageChanged extends AccountStatementEvent {
  const PageChanged(this.page);

  final int page;
}

class StartDateChanged extends AccountStatementEvent {
  const StartDateChanged(this.startDate);
  final String startDate;
}

class EndDateChanged extends AccountStatementEvent {
  const EndDateChanged(this.endDate);
  final String endDate;
}
