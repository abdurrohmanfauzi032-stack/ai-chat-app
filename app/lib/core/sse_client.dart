import 'dart:async';
import 'dart:convert';

class SseEvent {
  final String event;
  final Map<String, dynamic> data;

  const SseEvent({required this.event, required this.data});
}

/// Mengubah byte stream HTTP (text/event-stream) menjadi [SseEvent].
Stream<SseEvent> parseSseStream(Stream<List<int>> byteStream) async* {
  String currentEvent = 'message';
  final dataLines = <String>[];

  final lineStream = byteStream
      .transform(utf8.decoder)
      .transform(const LineSplitter());

  await for (final line in lineStream) {
    if (line.isEmpty) {
      if (dataLines.isNotEmpty) {
        final rawData = dataLines.join('\n');
        Map<String, dynamic> decoded;
        try {
          final parsed = jsonDecode(rawData);
          decoded = parsed is Map<String, dynamic> ? parsed : {'value': parsed};
        } catch (_) {
          decoded = {'raw': rawData};
        }
        yield SseEvent(event: currentEvent, data: decoded);
      }
      currentEvent = 'message';
      dataLines.clear();
      continue;
    }

    if (line.startsWith(':')) {
      continue;
    }

    if (line.startsWith('event:')) {
      currentEvent = line.substring(6).trim();
    } else if (line.startsWith('data:')) {
      dataLines.add(line.substring(5).trimLeft());
    }
  }

  if (dataLines.isNotEmpty) {
    final rawData = dataLines.join('\n');
    try {
      final parsed = jsonDecode(rawData);
      final decoded = parsed is Map<String, dynamic> ? parsed : {'value': parsed};
      yield SseEvent(event: currentEvent, data: decoded);
    } catch (_) {
      yield SseEvent(event: currentEvent, data: {'raw': rawData});
    }
  }
}
