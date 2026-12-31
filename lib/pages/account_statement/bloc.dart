import 'package:bloc/bloc.dart';
import 'package:app/common/entities/entities.dart';

part 'event.dart';
part 'state.dart';

class AccountStatementBloc
    extends Bloc<AccountStatementEvent, AccountStatementState> {
  // Ignore responses from requests superseded by a refresh or filter change.
  int recordsRequestVersion = 0;

  AccountStatementBloc() : super(const AccountStatementState()) {
    on<PageChanged>(_onPageChanged);
    on<StartDateChanged>(_onStartDateChanged);
    on<EndDateChanged>(_onEndDateChanged);
    on<AccountStatementChanged>(_onAccountStatementChanged);
  }

  void _onAccountStatementChanged(
    AccountStatementChanged event,
    Emitter<AccountStatementState> emit,
  ) {
    if (event.version != recordsRequestVersion) return;
    emit(AccountStatementState(
      version: event.version,
      owner: event.owner,
      startDate: event.reset ? '' : state.startDate,
      endDate: event.reset ? '' : state.endDate,
      accountStatement: event.accountStatement,
      loading: event.loading,
      failed: !event.loading && event.accountStatement == null,
    ));
  }

  void _onPageChanged(
    PageChanged event,
    Emitter<AccountStatementState> emit,
  ) {
    emit(state.copyWith(page: event.page));
  }

  void _onStartDateChanged(
    StartDateChanged event,
    Emitter<AccountStatementState> emit,
  ) {
    if (event.startDate == state.startDate) return;
    emit(AccountStatementState(
      version: ++recordsRequestVersion,
      startDate: event.startDate,
      endDate: state.endDate,
    ));
  }

  void _onEndDateChanged(
    EndDateChanged event,
    Emitter<AccountStatementState> emit,
  ) {
    if (event.endDate == state.endDate) return;
    emit(AccountStatementState(
      version: ++recordsRequestVersion,
      startDate: state.startDate,
      endDate: event.endDate,
    ));
  }
}
