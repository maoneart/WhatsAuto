import 'package:flutter/material.dart';
import '../models/menu_node.dart';
import '../models/app_settings.dart';
import '../services/storage_service.dart';
import '../services/auto_reply_engine.dart';
import '../theme/ios_theme.dart';

class TestReplySimulatorScreen extends StatefulWidget {
  final String? initialMessage;

  const TestReplySimulatorScreen({super.key, this.initialMessage});

  @override
  State<TestReplySimulatorScreen> createState() => _TestReplySimulatorScreenState();
}

class _TestReplySimulatorScreenState extends State<TestReplySimulatorScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<_ChatMessage> _messages = [];

  AutoReplyEngine? _engine;
  bool _isLoading = true;
  bool _isSimulatingGroup = false;

  @override
  void initState() {
    super.initState();
    _initEngine();
  }

  Future<void> _initEngine() async {
    final projects = await StorageService.loadMenuProjects();
    final projectNodesMap = {for (var p in projects) p.id: p.nodes};
    final activeProject = await StorageService.loadActiveProject();
    final settings = await StorageService.loadSettings();
    final keywordReplies = await StorageService.loadKeywordReplies();
    final sheetConfig = await StorageService.loadSpreadsheetConfig();

    _engine = AutoReplyEngine(
      nodes: activeProject?.nodes ?? [],
      keywordReplies: keywordReplies,
      sheetItems: sheetConfig.items,
      isSheetEnabled: sheetConfig.isEnabled,
      settings: settings,
      projectNodes: projectNodesMap,
    );

    setState(() {
      _isLoading = false;
    });

    // Kirim sapaan awal bot simulasi atau langsung uji pesan awal dari tombol ➤
    final autoTest = widget.initialMessage?.trim() ?? '';
    if (autoTest.isNotEmpty) {
      _sendMessage(autoTest);
    } else {
      _simulateInitialGreeting();
    }
  }

  void _simulateInitialGreeting() {
    if (_engine == null) return;
    const greeting = '👋 Halo! Asisten MaoneAuto siap melayani Anda.\n\nKetik *menu* atau kirim kata kunci yang Anda atur untuk membuka Menu Balas interaktif.';
    setState(() {
      _messages.add(_ChatMessage(
        text: greeting,
        isUser: false,
        time: _getCurrentTime(),
      ));
    });
  }

  String _getCurrentTime() {
    final now = DateTime.now();
    return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }

  void _sendMessage(String text) {
    final clean = text.trim();
    if (clean.isEmpty || _engine == null) return;

    _textController.clear();

    setState(() {
      // Tambah pesan user
      _messages.add(_ChatMessage(
        text: clean,
        isUser: true,
        time: _getCurrentTime(),
      ));
    });

    _scrollToBottom();

    // Simulasi delay pengetikan bot (250ms)
    Future.delayed(const Duration(milliseconds: 250), () async {
      final reply = await _engine!.processMessageAsync(
        senderId: _isSimulatingGroup ? 'Budi Santoso @ Grup Diskusi' : 'Budi Santoso',
        incomingMessage: clean,
        isGroup: _isSimulatingGroup,
      );

      if (!mounted) return;

      setState(() {
        if (reply.trim().isEmpty) {
          _messages.add(_ChatMessage(
            text: '🔇 *(Pesan diabaikan: Tidak cocok dengan aturan terdaftar)*',
            isUser: false,
            time: _getCurrentTime(),
          ));
        } else {
          final parts = reply
              .split(AutoReplyEngine.multiReplySeparator)
              .map((p) => p.trim())
              .where((p) => p.isNotEmpty)
              .toList();
          for (final part in parts) {
            _messages.add(_ChatMessage(
              text: part,
              isUser: false,
              time: _getCurrentTime(),
            ));
          }
        }
      });

      _scrollToBottom();
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _getAiStatusSubtitle() {
    if (_engine == null) return 'memuat...';
    final s = _engine!.settings;
    if (!s.aiReplyEnabled) {
      return 'online • AI Nonaktif';
    }
    final activeForMode = _isSimulatingGroup ? s.aiReplyGroup : s.aiReplyPersonal;
    if (!activeForMode) {
      return 'online • AI Off (${_isSimulatingGroup ? "Grup" : "Japri"})';
    }
    final provName = s.aiProvider == 'gemini' ? 'Gemini' : '9Router';
    return 'online • AI Aktif ($provName)';
  }

  bool _isAiActiveForCurrentMode() {
    if (_engine == null) return false;
    final s = _engine!.settings;
    return s.aiReplyEnabled && (_isSimulatingGroup ? s.aiReplyGroup : s.aiReplyPersonal);
  }

  void _resetChat() {
    _engine?.resetSession('Budi Santoso');
    _engine?.resetSession('Budi Santoso @ Grup Diskusi');
    _engine?.resetSession('simulator_user');
    setState(() {
      _messages.clear();
      _isLoading = true;
    });
    _initEngine();
  }

  @override
  Widget build(BuildContext context) {
    final p = IosPalette.of(context);

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.surface,
        elevation: 0,
        titleSpacing: 0,
        shape: Border(
          bottom: BorderSide(color: p.divider.withOpacity(0.5), width: 0.5),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: p.textPrimary, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Row(
          children: [
            const CircleAvatar(
              radius: 17,
              backgroundColor: IosPalette.accent,
              child: Icon(Icons.bolt_rounded, color: Colors.white, size: 17),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tanggapan Uji',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                ),
                Text(
                  _isSimulatingGroup ? 'Mode Grup' : 'Mode Pribadi',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: _isAiActiveForCurrentMode() ? IosPalette.accent : p.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            icon: Icon(Icons.more_horiz_rounded, color: p.textPrimary, size: 22),
            color: p.surface,
            onSelected: (val) {
              if (val == 'toggle_mode') {
                setState(() {
                  _isSimulatingGroup = !_isSimulatingGroup;
                });
              } else if (val == 'reset') {
                _resetChat();
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'toggle_mode',
                child: Row(
                  children: [
                    Icon(
                      _isSimulatingGroup ? Icons.person_rounded : Icons.groups_rounded,
                      color: IosPalette.accent,
                      size: 19,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _isSimulatingGroup ? 'Ganti ke Mode Pribadi' : 'Ganti ke Mode Grup',
                      style: TextStyle(color: p.textPrimary, fontSize: 14),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'reset',
                child: Row(
                  children: [
                    const Icon(Icons.refresh_rounded, color: IosPalette.iosBlue, size: 19),
                    const SizedBox(width: 10),
                    Text(
                      'Reset Obrolan',
                      style: TextStyle(color: p.textPrimary, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: IosPalette.accent))
          : Column(
              children: [
                // Area Bubble Chat (Bersih seperti WhatsApp / iMessage)
                Expanded(
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                    itemCount: _messages.length,
                    itemBuilder: (ctx, index) {
                      final msg = _messages[index];
                      return _buildMessageBubble(p, msg);
                    },
                  ),
                ),

                // Bottom Input Bar
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: p.surface,
                    border: Border(
                      top: BorderSide(color: p.divider.withOpacity(0.5), width: 0.5),
                    ),
                  ),
                  child: SafeArea(
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: p.bg,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: p.divider.withOpacity(0.45),
                                width: 0.5,
                              ),
                            ),
                            child: TextField(
                              controller: _textController,
                              style: TextStyle(color: p.textPrimary, fontSize: 14.5),
                              onSubmitted: _sendMessage,
                              decoration: InputDecoration(
                                hintText: 'Ketik pesan...',
                                hintStyle: TextStyle(color: p.textSecondary),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                border: InputBorder.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        CircleAvatar(
                          radius: 21,
                          backgroundColor: IosPalette.accent,
                          child: IconButton(
                            icon: const Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 20),
                            onPressed: () => _sendMessage(_textController.text),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildMessageBubble(IosPalette p, _ChatMessage msg) {
    final isUser = msg.isUser;
    final bubbleColor = isUser ? IosPalette.accent : p.surface;
    final textColor = isUser ? Colors.white : p.textPrimary;
    final timeColor = isUser ? Colors.white.withOpacity(0.75) : p.textSecondary;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isUser ? 18 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 18),
          ),
          border: (!isUser && !p.isDark)
              ? Border.all(color: Colors.black.withOpacity(0.05), width: 0.5)
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              msg.text,
              style: TextStyle(
                color: textColor,
                fontSize: 14.5,
                height: 1.38,
              ),
            ),
            const SizedBox(height: 3),
            Align(
              alignment: Alignment.bottomRight,
              child: Text(
                msg.time,
                style: TextStyle(
                  color: timeColor,
                  fontSize: 10.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatMessage {
  final String text;
  final bool isUser;
  final String time;

  _ChatMessage({
    required this.text,
    required this.isUser,
    required this.time,
  });
}
