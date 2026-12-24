import 'dart:typed_data';

import 'package:dio/dio.dart';

/// 一個假的回應。
class FakeNetResponse {
  const FakeNetResponse(
    this.status, {
    this.body = '',
    this.location,
    this.setCookies = const [],
  });

  final int status;
  final String body;
  final String? location;
  final List<String> setCookies;
}

/// 假的 dio adapter：記下每個請求，依序回 [responses]（用完了就丟錯）。
/// 不碰網路。
class FakeNetAdapter implements HttpClientAdapter {
  FakeNetAdapter(this.responses);

  final List<FakeNetResponse> responses;
  final List<RequestOptions> requests = [];
  bool closed = false;

  /// 設了就不回 [responses]，改丟這個（模擬連線錯誤）。
  Object? error;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (error != null) throw error!;
    if (requests.length > responses.length) {
      throw StateError('多送了一個請求：${options.uri}');
    }
    final r = responses[requests.length - 1];
    return ResponseBody.fromString(
      r.body,
      r.status,
      headers: {
        'content-type': ['text/html; charset=utf-8'],
        if (r.location != null) 'location': [r.location!],
        if (r.setCookies.isNotEmpty) 'set-cookie': r.setCookies,
      },
    );
  }

  @override
  void close({bool force = false}) => closed = true;
}
