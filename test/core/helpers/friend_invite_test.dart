import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/helpers/friend_invite.dart';
import 'package:openreads/core/nostr/keys.dart';

void main() {
  final key = publicKeyOf(generatePrivateKey());
  const id = '0123456789abcdef0123456789abcdef';

  test('a QR code goes back to the invite', () {
    final text = FriendInvite(cardId: id, publicKey: key, name: 'そら').encode();
    final invite = FriendInvite.parse(text)!;
    expect(invite.cardId, id);
    expect(invite.publicKey, key);
    expect(invite.name, 'そら');
  });

  test('other QR codes and bad keys are not invites', () {
    expect(FriendInvite.parse('https://example.com'), isNull);
    expect(FriendInvite.parse('{"t": "openreads-ja-friend", "v": 1}'), isNull);
    // not a point on the curve
    final bad =
        FriendInvite(cardId: id, publicKey: '0' * 64, name: 'a').encode();
    expect(FriendInvite.parse(bad), isNull);
    final newer = FriendInvite(cardId: id, publicKey: key, name: 'a')
        .encode()
        .replaceFirst('"v":1', '"v":2');
    expect(FriendInvite.parse(newer), isNull);
  });
}
