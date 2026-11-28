import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

class PcClientService {
  final String ip;
  final int httpPort;
  final int wsPort;
  String? token;
  WebSocketChannel? _ws;

  PcClientService({
    required this.ip,
    this.httpPort = 8765,
    this.wsPort = 8766,
    this.token,
  });

  String get _baseHttp => 'http://$ip:$httpPort';
  String get _wsUrl => 'ws://$ip:$wsPort';

  Future<bool> pairWithPin(String pin) async {
    final res = await http
        .post(
          Uri.parse('$_baseHttp/pair'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'pin': pin.trim()}),
        )
        .timeout(const Duration(seconds: 6));

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (data['ok'] == true && data['token'] != null) {
        token = data['token'].toString();
        return true;
      }
    }
    return false;
  }

  // Mode 1: Share full text to PC
  Future<bool> shareTextToPc(String unicodeText, {String? specialKey}) async {
    if (token == null) return false;
    final res = await http
        .post(
          Uri.parse('$_baseHttp/send-text'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'token': token,
            'type': 'send_text',
            'text': unicodeText,
            if (specialKey != null) 'special_key': specialKey,
          }),
        )
        .timeout(const Duration(seconds: 6));

    if (res.statusCode != 200) return false;
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return data['ok'] == true;
  }

  // Mode 2: Connect WebSocket for live voice chunks
  Future<void> connectLiveSocket() async {
    if (_ws != null || token == null) return;
    _ws = WebSocketChannel.connect(Uri.parse(_wsUrl));
    _ws!.sink.add(jsonEncode({
      'type': 'auth',
      'token': token,
    }));
  }

  void sendLiveChunk(String chunkText) {
    if (_ws == null || token == null || chunkText.trim().isEmpty) return;
    _ws!.sink.add(jsonEncode({
      'type': 'live_chunk',
      'token': token,
      'text': chunkText,
    }));
  }

  void sendSpecialKey(String key) {
    if (_ws == null || token == null) return;
    _ws!.sink.add(jsonEncode({
      'type': 'control',
      'token': token,
      'action': 'special_key',
      'key': key,
    }));
  }

  void disconnectLiveSocket() {
    _ws?.sink.close();
    _ws = null;
  }
}
