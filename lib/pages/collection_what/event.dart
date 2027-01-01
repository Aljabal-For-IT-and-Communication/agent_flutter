part of 'bloc.dart';

abstract class CollectionWhatEvent {
  const CollectionWhatEvent();
}

class CollectionOpened extends CollectionWhatEvent {
  const CollectionOpened();
}

class CollectionResultChanged extends CollectionWhatEvent {
  const CollectionResultChanged(
      this.version, this.amount, this.agentCollectRecordList,
      {this.archive});
  final ArchivePeriod? archive;

  final int version;
  final String amount;
  final List<AgentCollectRecordData> agentCollectRecordList;
}

class PageChanged extends CollectionWhatEvent {
  const PageChanged(this.page);

  final int page;
}

class IsMoreChanged extends CollectionWhatEvent {
  const IsMoreChanged(this.isMore);

  final bool isMore;
}

class StartDateChanged extends CollectionWhatEvent {
  const StartDateChanged(this.startDate);
  final String startDate;
}

class EndDateChanged extends CollectionWhatEvent {
  const EndDateChanged(this.endDate);
  final String endDate;
}
