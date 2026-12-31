part of 'bloc.dart';

class HomeState {
  const HomeState({
    this.shippingOperationList = const <ShippingOperationData>[],
    this.pendingTransactions = const <PendingTransactionData>[],
    this.page = 0,
    this.userProfile,
    this.suspended = false,
  });

  final List<ShippingOperationData> shippingOperationList;
  final List<PendingTransactionData> pendingTransactions;
  final int page;
  final UserItem? userProfile;
  final bool suspended;

  HomeState copyWith({
    List<ShippingOperationData>? shippingOperationList,
    List<PendingTransactionData>? pendingTransactions,
    int? page,
    UserItem? userProfile,
    bool? suspended,
  }) {
    return HomeState(
      shippingOperationList:
          shippingOperationList ?? this.shippingOperationList,
      pendingTransactions: pendingTransactions ?? this.pendingTransactions,
      page: page ?? this.page,
      userProfile: userProfile ?? this.userProfile,
      suspended: suspended ?? this.suspended,
    );
  }
}
