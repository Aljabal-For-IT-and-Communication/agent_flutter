part of 'bloc.dart';

class ShippingOperationState {
  final ArchivePeriod? archive;
  const ShippingOperationState({
    this.archive,
    this.shippingOperationList = const <ShippingOperationData>[],
    this.page = 0,
    this.isMore = false,
    this.day = "",
  });

  final int page;
  final bool isMore;
  final String day;
  final List<ShippingOperationData> shippingOperationList;

  ShippingOperationState copyWith({
    ArchivePeriod? archive,
    bool clearArchive = false,
    List<ShippingOperationData>? shippingOperationList,
    String? day,
    int? page,
    bool? isMore,
  }) {
    return ShippingOperationState(
      archive: clearArchive ? null : archive ?? this.archive,
      shippingOperationList:
          shippingOperationList ?? this.shippingOperationList,
      day: day ?? this.day,
      page: page ?? this.page,
      isMore: isMore ?? this.isMore,
    );
  }
}
