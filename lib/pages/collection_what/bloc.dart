import 'package:app/common/entities/entities.dart';
import 'package:bloc/bloc.dart';

part 'event.dart';
part 'state.dart';

class CollectionWhatBloc
    extends Bloc<CollectionWhatEvent, CollectionWhatState> {
  int recordsRequestVersion = 0;
  bool recordsLoading = false;

  void _invalidateRecords() {
    recordsRequestVersion++;
    recordsLoading = false;
  }

  CollectionWhatBloc() : super(const CollectionWhatState()) {
    on<PageChanged>(_onPageChanged);
    on<StartDateChanged>(_onStartDateChanged);
    on<EndDateChanged>(_onEndDateChanged);
    on<CollectionOpened>((event, emit) {
      _invalidateRecords();
      emit(const CollectionWhatState());
    });
    on<CollectionResultChanged>((event, emit) {
      // A filter edit can be queued before a completed response is applied.
      if (event.version != recordsRequestVersion) return;
      emit(state.copyWith(
          amount: event.amount,
          agentCollectRecordList: event.agentCollectRecordList));
    });
    on<IsMoreChanged>(_onIsMoreChanged);
  }

  void _onIsMoreChanged(
    IsMoreChanged event,
    Emitter<CollectionWhatState> emit,
  ) {
    emit(state.copyWith(isMore: event.isMore));
  }

  void _onPageChanged(
    PageChanged event,
    Emitter<CollectionWhatState> emit,
  ) {
    emit(state.copyWith(page: event.page));
  }

  void _onStartDateChanged(
    StartDateChanged event,
    Emitter<CollectionWhatState> emit,
  ) {
    if (event.startDate == state.startDate) return;
    _invalidateRecords();
    emit(CollectionWhatState(
        startDate: event.startDate, endDate: state.endDate));
  }

  void _onEndDateChanged(
    EndDateChanged event,
    Emitter<CollectionWhatState> emit,
  ) {
    if (event.endDate == state.endDate) return;
    _invalidateRecords();
    emit(CollectionWhatState(
        startDate: state.startDate, endDate: event.endDate));
  }
}
