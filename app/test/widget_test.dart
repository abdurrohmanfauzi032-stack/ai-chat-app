import 'dart:async';
import 'dart:convert';

import 'package:ai_chat_app/core/sse_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parseSseStream parses event name and JSON data', () async {
    const raw = 'event: user_saved\n'
        'data: {"message_id":"1","title":"Halo"}\n\n'
        'event: chunk\n'
        'data: {"text":"Hai!"}\n\n';

    final stream = Stream<List<int>>.value(utf8.encode(raw));
    final events = await parseSseStream(stream).toList();

    expect(events.length, 2);
    expect(events[0].event, 'user_saved');
    expect(events[0].data['title'], 'Halo');
    expect(events[1].event, 'chunk');
    expect(events[1].data['text'], 'Hai!');
  });
}
