import 'dart:io';
import 'dart:math';

import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:openreads/core/helpers/friends.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/reading_card.dart';

/// A friend whose reading card I have
class Friend {
  const Friend({
    required this.friendId,
    required this.cardId,
    required this.name,
    required this.updatedAt,
    required this.bookCount,
    this.pubkey,
  });

  /// The id on this phone
  final String friendId;

  /// The id on the friend's cards
  final String cardId;
  final String name;
  final DateTime updatedAt;
  final int bookCount;

  /// The friend's key, once cards are signed (#33)
  final String? pubkey;

  Map<String, dynamic> toJson() => {
        'friend_id': friendId,
        'card_id': cardId,
        'name': name,
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'book_count': bookCount,
        if (pubkey != null) 'pubkey': pubkey,
      };

  static Friend? fromJson(Object? json) {
    if (json is! Map) return null;
    final updatedAt = DateTime.tryParse('${json['updated_at']}');
    if (json['friend_id'] is! String ||
        json['card_id'] is! String ||
        updatedAt == null) {
      return null;
    }
    return Friend(
      friendId: json['friend_id'],
      cardId: json['card_id'],
      name: json['name'] is String ? json['name'] : '?',
      updatedAt: updatedAt,
      bookCount: json['book_count'] is int ? json['book_count'] : 0,
      pubkey: json['pubkey'] is String ? json['pubkey'] : null,
    );
  }
}

class FriendsState {
  const FriendsState({
    this.myId = '',
    this.myName = '',
    this.scope = const ShareScope(),
    this.lastSharedAt,
    this.sharedFinishedCount = 0,
    this.friends = const [],
    this.hidden = const {},
    this.cards = const {},
  });

  /// The id on my cards
  final String myId;
  final String myName;
  final ShareScope scope;
  final DateTime? lastSharedAt;

  /// How many times I had finished books when I last sent my card
  final int sharedFinishedCount;
  final List<Friend> friends;

  /// Recommendations I'm not interested in
  final Set<String> hidden;

  /// The cards of the friends by the friend id, kept in files
  final Map<String, ReadingCard> cards;

  List<FriendCard> get friendCards => [
        for (final friend in friends)
          if (cards[friend.friendId] != null)
            FriendCard(
                friendId: friend.friendId, card: cards[friend.friendId]!),
      ];

  Friend? friendWithCardId(String cardId) {
    for (final friend in friends) {
      if (friend.cardId == cardId) return friend;
    }
    return null;
  }

  FriendsState copyWith({
    String? myId,
    String? myName,
    ShareScope? scope,
    DateTime? lastSharedAt,
    int? sharedFinishedCount,
    List<Friend>? friends,
    Set<String>? hidden,
    Map<String, ReadingCard>? cards,
  }) {
    return FriendsState(
      myId: myId ?? this.myId,
      myName: myName ?? this.myName,
      scope: scope ?? this.scope,
      lastSharedAt: lastSharedAt ?? this.lastSharedAt,
      sharedFinishedCount: sharedFinishedCount ?? this.sharedFinishedCount,
      friends: friends ?? this.friends,
      hidden: hidden ?? this.hidden,
      cards: cards ?? this.cards,
    );
  }
}

/// My reading card and the cards of my friends (#32)
class FriendsCubit extends HydratedCubit<FriendsState> {
  FriendsCubit() : super(const FriendsState()) {
    if (state.myId.isEmpty) emit(state.copyWith(myId: randomId()));
    _loadCards();
  }

  /// 16 random bytes in hex
  static String randomId() {
    final random = Random.secure();
    return List.generate(16, (_) => random.nextInt(256))
        .map((e) => e.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  Directory get _directory =>
      Directory('${appDocumentsDirectory.path}/friends');

  File _cardFile(String friendId) => File('${_directory.path}/$friendId.json');

  Future<void> _loadCards() async {
    final cards = <String, ReadingCard>{};
    for (final friend in state.friends) {
      try {
        final file = _cardFile(friend.friendId);
        if (!await file.exists()) continue;
        cards[friend.friendId] = ReadingCard.decode(await file.readAsBytes());
      } catch (_) {
        // a broken file, the friend can send the card again
      }
    }
    if (isClosed) return;
    // a card imported meanwhile is newer
    emit(state.copyWith(cards: {...cards, ...state.cards}));
  }

  void setMyName(String name) => emit(state.copyWith(myName: name.trim()));

  void setScope(ShareScope scope) => emit(state.copyWith(scope: scope));

  void markShared(DateTime now, int finishedCount) => emit(state.copyWith(
        lastSharedAt: now,
        sharedFinishedCount: finishedCount,
      ));

  /// Keeps the card as the latest one of the friend
  Future<void> importCard(ReadingCard card) async {
    final existing = state.friendWithCardId(card.fromId);
    final friendId = existing?.friendId ?? randomId();

    await _directory.create(recursive: true);
    final file = _cardFile(friendId);
    final temp = File('${file.path}.tmp');
    await temp.writeAsBytes(card.encode(), flush: true);
    await temp.rename(file.path);

    final friend = Friend(
      friendId: friendId,
      cardId: card.fromId,
      name: card.fromName,
      updatedAt: card.updatedAt,
      bookCount: card.books.length,
      pubkey: existing?.pubkey,
    );
    emit(state.copyWith(
      friends: [
        for (final e in state.friends)
          if (e.friendId != friendId) e,
        friend,
      ],
      cards: {...state.cards, friendId: card},
    ));
  }

  Future<void> removeFriend(String friendId) async {
    emit(state.copyWith(
      friends: state.friends.where((e) => e.friendId != friendId).toList(),
      cards: {...state.cards}..remove(friendId),
    ));
    try {
      await _cardFile(friendId).delete();
    } catch (_) {}
  }

  void hide(Iterable<String> keys) =>
      emit(state.copyWith(hidden: {...state.hidden, ...keys}));

  @override
  FriendsState? fromJson(Map<String, dynamic> json) {
    final scope = json['scope'];
    final friends = json['friends'];
    final hidden = json['hidden'];
    return FriendsState(
      myId: json['my_id'] is String ? json['my_id'] : '',
      myName: json['my_name'] is String ? json['my_name'] : '',
      scope: scope is Map
          ? ShareScope(
              toRead: scope['to_read'] == true,
              unfinished: scope['unfinished'] == true,
              wanted: scope['wanted'] == true,
            )
          : const ShareScope(),
      lastSharedAt: json['last_shared_at'] is String
          ? DateTime.tryParse(json['last_shared_at'])
          : null,
      sharedFinishedCount: json['shared_finished_count'] is int
          ? json['shared_finished_count']
          : 0,
      friends: friends is List
          ? friends.map(Friend.fromJson).whereType<Friend>().toList()
          : const [],
      hidden: hidden is List ? hidden.whereType<String>().toSet() : const {},
    );
  }

  @override
  Map<String, dynamic>? toJson(FriendsState state) => {
        'my_id': state.myId,
        'my_name': state.myName,
        'scope': {
          'to_read': state.scope.toRead,
          'unfinished': state.scope.unfinished,
          'wanted': state.scope.wanted,
        },
        if (state.lastSharedAt != null)
          'last_shared_at': state.lastSharedAt!.toUtc().toIso8601String(),
        'shared_finished_count': state.sharedFinishedCount,
        'friends': [for (final friend in state.friends) friend.toJson()],
        'hidden': state.hidden.toList(),
      };
}
