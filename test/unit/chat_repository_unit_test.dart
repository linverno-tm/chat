import 'package:chat/features/chats/data/chat_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('buildDeterministicChatId returns stable id', () {
    final id1 = buildDeterministicChatId('b_uid', 'a_uid');
    final id2 = buildDeterministicChatId('a_uid', 'b_uid');

    expect(id1, equals('a_uid_b_uid'));
    expect(id2, equals('a_uid_b_uid'));
    expect(id1, equals(id2));
  });
}
