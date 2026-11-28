import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:open_filex/open_filex.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'ota_service.dart';
import 'pc_client_service.dart';

const String kManifestUrl =
    'https://raw.githubusercontent.com/your-org/voice-kruti/main/version.json';
const int kCurrentVersionCode = 1;

class VoiceKrutiMainScreen extends StatefulWidget {
  const VoiceKrutiMainScreen({super.key});

  @override
  State<VoiceKrutiMainScreen> createState() => _VoiceKrutiMainScreenState();
}

class _VoiceKrutiMainScreenState extends State<VoiceKrutiMainScreen> {
  // 0 = Mode 1 (Share Text to PC), 1 = Mode 2 (Live Type)
  int _selectedMode = 0;

  PcClientService? _pcClient;
  bool _isConnected = false;
  String _statusMessage = 'Not paired with PC';

  final SpeechToText _speech = SpeechToText();
  bool _speechReady = false;
  bool _isListening = false;
  String _lastSentLiveText = '';

  final TextEditingController _textController = TextEditingController();
  final TextEditingController _ipController = TextEditingController();
  final TextEditingController _pinController = TextEditingController();

  late final OtaService _otaService;
  MobileUpdateInfo? _pendingUpdate;
  int _downloadProgress = 0;
  bool _isDownloadingUpdate = false;

  @override
  void initState() {
    super.initState();
    _otaService = OtaService(
      manifestUrl: kManifestUrl,
      currentVersionCode: kCurrentVersionCode,
    );
    _initSpeech();
    _checkOtaSilent();
  }

  Future<void> _initSpeech() async {
    try {
      _speechReady = await _speech.initialize(
        onStatus: (status) {
          if (status == 'notListening' && mounted) {
            setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (mounted) {
            setState(() => _isListening = false);
          }
        },
      );
    } catch (_) {
      _speechReady = false;
    }
    if (mounted) setState(() {});
  }

  Future<void> _checkOtaSilent() async {
    try {
      final info = await _otaService.checkForUpdate();
      if (info != null && info.available && mounted) {
        setState(() => _pendingUpdate = info);
      }
    } catch (_) {
      // Ignore offline/network error on startup
    }
  }

  Future<void> _startUpdateFlow(MobileUpdateInfo info) async {
    setState(() {
      _isDownloadingUpdate = true;
      _downloadProgress = 0;
    });
    try {
      final apkFile = await _otaService.downloadAndVerifyApk(
        info,
        onProgress: (pct) {
          if (mounted) setState(() => _downloadProgress = pct);
        },
      );
      if (mounted) {
        setState(() => _isDownloadingUpdate = false);
        await OpenFilex.open(apkFile.path);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isDownloadingUpdate = false);
        _showSnack('Update error: $e');
      }
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _connectToPc(String ip, String pin) async {
    final cleanIp = ip.trim();
    final cleanPin = pin.trim();
    if (cleanIp.isEmpty || cleanPin.isEmpty) {
      _showSnack('Enter both PC IP and 6-digit PIN');
      return;
    }

    setState(() => _statusMessage = 'Pairing with $cleanIp...');
    final client = PcClientService(ip: cleanIp, httpPort: 8765, wsPort: 8766);
    try {
      final paired = await client.pairWithPin(cleanPin);
      if (!paired) {
        setState(() {
          _isConnected = false;
          _statusMessage = 'Invalid PIN';
        });
        _showSnack('Pairing failed: check PIN');
        return;
      }

      await client.connectLiveSocket();
      setState(() {
        _pcClient = client;
        _isConnected = true;
        _statusMessage = 'Connected to $cleanIp';
      });
      _showSnack('PC connected successfully');
    } catch (e) {
      setState(() {
        _isConnected = false;
        _statusMessage = 'Connection failed';
      });
      _showSnack('Could not reach PC: $e');
    }
  }

  void _openPairingSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Pair with PC App',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _ipController,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'PC Local IP (e.g. 192.168.1.15)',
                  filled: true,
                  fillColor: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _pinController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: '6-Digit PIN',
                  filled: true,
                  fillColor: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openQrScanner();
                      },
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text('Scan QR'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _connectToPc(_ipController.text, _pinController.text);
                      },
                      child: const Text('Connect'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _openQrScanner() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          appBar: AppBar(title: const Text('Scan PC QR Code')),
          body: MobileScanner(
            onDetect: (capture) {
              final raw = capture.barcodes.firstOrNull?.rawValue;
              if (raw == null) return;
              try {
                final data = jsonDecode(raw) as Map<String, dynamic>;
                final ip = (data['ip'] ?? '').toString();
                final pin = (data['pin'] ?? '').toString();
                _ipController.text = ip;
                _pinController.text = pin;
                Navigator.pop(ctx);
                _connectToPc(ip, pin);
              } catch (_) {
                Navigator.pop(ctx);
                _showSnack('Invalid QR code');
              }
            },
          ),
        ),
      ),
    );
  }

  Future<void> _toggleMic() async {
    if (!_speechReady) {
      await _initSpeech();
      if (!_speechReady) {
        _showSnack('Speech recognition unavailable on device');
        return;
      }
    }

    if (_isListening) {
      await _speech.stop();
      setState(() => _isListening = false);
      return;
    }

    _lastSentLiveText = '';
    setState(() => _isListening = true);

    await _speech.listen(
      localeId: 'hi_IN',
      partialResults: true,
      onResult: (result) {
        final spoken = result.recognizedWords;
        if (!mounted) return;

        // Mode 1: populate text box for review before clicking "Share Text to PC"
        if (_selectedMode == 0) {
          setState(() => _textController.text = spoken);
          return;
        }

        // Mode 2: live stream newly added delta words to PC over WebSocket
        if (_selectedMode == 1 && _isConnected && _pcClient != null) {
          setState(() => _textController.text = spoken);
          if (spoken.startsWith(_lastSentLiveText)) {
            final delta = spoken.substring(_lastSentLiveText.length);
            if (delta.trim().isNotEmpty) {
              _pcClient!.sendLiveChunk(delta);
              _lastSentLiveText = spoken;
            }
          } else {
            // Engine revised sentence; send full current text as chunk
            _pcClient!.sendLiveChunk('$spoken ');
            _lastSentLiveText = spoken;
          }
        }
      },
    );
  }

  Future<void> _shareTextToPc({String? specialKey}) async {
    if (!_isConnected || _pcClient == null) {
      _showSnack('Pair with PC first');
      _openPairingSheet();
      return;
    }

    final text = _textController.text.trim();
    if (text.isEmpty && specialKey == null) {
      _showSnack('Speak or type Hindi text first');
      return;
    }

    final ok = await _pcClient!.shareTextToPc(text, specialKey: specialKey);
    if (ok) {
      _showSnack('Sent to PC');
    } else {
      _showSnack('Failed to send text to PC');
    }
  }

  void _sendQuickKey(String key) {
    if (!_isConnected || _pcClient == null) {
      _showSnack('Pair with PC first');
      return;
    }
    _pcClient!.sendSpecialKey(key);
  }

  @override
  void dispose() {
    _speech.stop();
    _pcClient?.disconnectLiveSocket();
    _textController.dispose();
    _ipController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        title: const Text('Voice → Kruti Dev 010', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          if (_pendingUpdate != null)
            IconButton(
              icon: const Badge(child: Icon(Icons.system_update, color: Colors.amber)),
              tooltip: 'Update Available',
              onPressed: () => _startUpdateFlow(_pendingUpdate!),
            ),
          IconButton(
            icon: const Icon(Icons.qr_code_2),
            tooltip: 'Pair PC',
            onPressed: _openPairingSheet,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Connection Banner
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _isConnected ? Colors.greenAccent.withOpacity(0.5) : Colors.orangeAccent.withOpacity(0.4),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _isConnected ? Icons.check_circle : Icons.link_off,
                    color: _isConnected ? Colors.greenAccent : Colors.orangeAccent,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _statusMessage,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ),
                  TextButton(
                    onPressed: _openPairingSheet,
                    child: Text(_isConnected ? 'Change' : 'Pair'),
                  ),
                ],
              ),
            ),

            if (_isDownloadingUpdate) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(value: _downloadProgress / 100),
              const SizedBox(height: 4),
              Text(
                'Downloading update... $_downloadProgress%',
                style: const TextStyle(color: Colors.amber, fontSize: 12),
              ),
            ],

            const SizedBox(height: 14),

            // Mode Switcher: Mode 1 vs Mode 2
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(
                  value: 0,
                  label: Text('Mode 1: Review & Share'),
                  icon: Icon(Icons.send_rounded),
                ),
                ButtonSegment(
                  value: 1,
                  label: Text('Mode 2: Live Type'),
                  icon: Icon(Icons.graphic_eq),
                ),
              ],
              selected: {_selectedMode},
              onSelectionChanged: (set) {
                setState(() {
                  _selectedMode = set.first;
                  _lastSentLiveText = '';
                });
              },
            ),

            const SizedBox(height: 14),

            // Text Box (Review in Mode 1 / Live transcript in Mode 2)
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: TextField(
                  controller: _textController,
                  maxLines: null,
                  expands: true,
                  style: const TextStyle(color: Colors.white, fontSize: 18, height: 1.4),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: _selectedMode == 0
                        ? 'Mic dabayein ya Hindi likhein, phir "Share Text to PC" dabayein...'
                        : 'Live Mode ON: Mic dabayein aur bolte jayein, PC par seedha type hoga...',
                    hintStyle: const TextStyle(color: Colors.white54, fontSize: 14),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Quick Helper Keys for Word / Excel
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ActionChip(
                    label: const Text('Space'),
                    onPressed: () => _sendQuickKey('space'),
                  ),
                  const SizedBox(width: 8),
                  ActionChip(
                    label: const Text('Tab (Excel)'),
                    onPressed: () => _sendQuickKey('tab'),
                  ),
                  const SizedBox(width: 8),
                  ActionChip(
                    label: const Text('Enter'),
                    onPressed: () => _sendQuickKey('enter'),
                  ),
                  const SizedBox(width: 8),
                  ActionChip(
                    label: const Text('Clear'),
                    onPressed: () {
                      _textController.clear();
                      _lastSentLiveText = '';
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Primary Action Controls
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: _toggleMic,
                      style: FilledButton.styleFrom(
                        backgroundColor: _isListening ? Colors.redAccent : const Color(0xFF2563EB),
                      ),
                      icon: Icon(_isListening ? Icons.mic_off : Icons.mic),
                      label: Text(_isListening ? 'Stop Mic' : 'Speak Hindi'),
                    ),
                  ),
                ),
                if (_selectedMode == 0) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: SizedBox(
                      height: 52,
                      child: FilledButton.icon(
                        onPressed: () => _shareTextToPc(),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF16A34A),
                        ),
                        icon: const Icon(Icons.share),
                        label: const Text('Share Text to PC'),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
