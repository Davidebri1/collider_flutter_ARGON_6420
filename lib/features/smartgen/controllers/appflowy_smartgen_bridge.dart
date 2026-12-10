import 'package:appflowy_board/appflowy_board.dart';
import '../models/smartgen_models.dart';
import '../state/smartgen_store.dart';

class SgAppFlowyCardItem extends AppFlowyGroupItem {
  final SmartCard card;
  SgAppFlowyCardItem(this.card);

  @override
  String get id => card.id;
}

/// Bridges [SmartGenStore] board columns and cards to `appflowy_board`'s
/// [AppFlowyBoardController] for Kanban column/card synchronization and drag reordering.
class AppFlowySmartGenBridge {
  final SmartGenStore store;
  final String boardId;
  late final AppFlowyBoardController boardController;
  final AppFlowyBoardScrollController scrollController = AppFlowyBoardScrollController();
  bool _syncing = false;

  AppFlowySmartGenBridge({required this.store, required this.boardId}) {
    boardController = AppFlowyBoardController(
      onMoveGroupItem: (groupId, fromIndex, toIndex) {
        if (_syncing) return;
        final cards = store.boardCards(boardId, status: groupId);
        if (fromIndex >= 0 && fromIndex < cards.length && toIndex >= 0 && toIndex < cards.length) {
          store.reorderBoardCard(boardId, cards[fromIndex].id, toIndex);
        }
      },
      onMoveGroupItemToGroup: (fromGroupId, fromIndex, toGroupId, toIndex) {
        if (_syncing) return;
        final cards = store.boardCards(boardId, status: fromGroupId);
        if (fromIndex >= 0 && fromIndex < cards.length) {
          store.moveCard(cards[fromIndex].id, status: toGroupId);
        }
      },
    );
    sync();
    store.addListener(sync);
  }

  void sync({String query = ''}) {
    _syncing = true;
    try {
      final q = query.trim().toLowerCase();
      for (final existingId in List<String>.from(boardController.groupIds)) {
        boardController.removeGroup(existingId);
      }
      for (final col in store.boardColumns(boardId)) {
        final cards = store.boardCards(boardId, status: col).where((c) {
          if (q.isEmpty) return true;
          return c.title.toLowerCase().contains(q) ||
              c.values.values.any((v) => v.toString().toLowerCase().contains(q)) ||
              c.assignee.toLowerCase().contains(q) ||
              c.tags.any((t) => t.toLowerCase().contains(q));
        }).toList();
        boardController.addGroup(
          AppFlowyGroupData<Map<String, dynamic>>(
            id: col,
            name: col,
            customData: {'count': cards.length},
            items: List<AppFlowyGroupItem>.from(cards.map(SgAppFlowyCardItem.new)),
          ),
        );
      }
    } finally {
      _syncing = false;
    }
  }

  void dispose() {
    store.removeListener(sync);
    boardController.dispose();
  }
}
