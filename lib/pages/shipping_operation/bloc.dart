import 'package:app/common/entities/archive_period.dart';
import 'package:bloc/bloc.dart';
import 'package:app/common/entities/entities.dart';

part 'event.dart';
part 'state.dart';

class ShippingOperationBloc
    extends Bloc<ShippingOperationEvent, ShippingOperationState> {
  // Ignore responses from requests superseded by a refresh or filter change.
  DateTime? earliest;
  int recordsRequestVersion = 0;

  ShippingOperationBloc() : super(const ShippingOperationState()) {
    on<ShippingOperationChanged>(_onShippingOperationChanged);
    on<PageChanged>(_onPageChanged);
    on<DayChanged>(_onDayChanged);
    on<IsMoreChanged>(_onIsMoreChanged);
  }

  void _onShippingOperationChanged(
    ShippingOperationChanged event,
    Emitter<ShippingOperationState> emit,
  ) {
    if (event.archive != null) earliest = event.archive!.boundary;
    emit(state.copyWith(
        archive: event.archive,
        clearArchive: event.archive == null,
        shippingOperationList: event.shippingOperationList));
  }

  void _onPageChanged(
    PageChanged event,
    Emitter<ShippingOperationState> emit,
  ) {
    emit(state.copyWith(page: event.page));
  }

  void _onIsMoreChanged(
    IsMoreChanged event,
    Emitter<ShippingOperationState> emit,
  ) {
    emit(state.copyWith(isMore: event.isMore));
  }

  void _onDayChanged(
    DayChanged event,
    Emitter<ShippingOperationState> emit,
  ) {
    if (event.day == state.day) return;
    recordsRequestVersion++;
    emit(state.copyWith(
        clearArchive: true,
        shippingOperationList: const [],
        isMore: false,
        day: event.day));
  }
}
