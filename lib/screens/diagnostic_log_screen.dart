import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/ios_theme.dart';
import '../widgets/autoresponder_rule_card.dart';
import '../widgets/glassmorphism_modal.dart';

class DiagnosticLogScreen extends StatefulWidget {
  const DiagnosticLogScreen({super.key});

  @override
  State<DiagnosticLogScreen> createState() => _DiagnosticLogScreenState();
}

class _DiagnosticLogScreenState extends State<DiagnosticLogScreen> with SingleTickerProviderStateMixin {
  static const MethodChannel _platformChannel = MethodChannel('com.maoneart.maoneauto/service');

  late final TabController _tabController;
  List<String> _liveLogs = [];
  List<Map<String, dynamic>> _dbLogs = [];
  Map<String, dynamic> _stats = {};
  bool _isLoading = true;
  bool _isNotificationPermissionGranted = false;
  bool _isListenerConnected = false;
  Timer? _pollingTimer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _fetchAll();
    _pollingTimer = Timer.periodic(const Duration(seconds: 3), (_) => _fetchLiveOnly());
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchAll() async {
    try {
      final isEnabled = await _platformChannel.invokeMethod<bool>('isNotificationServiceEnabled') ?? false;
      final isConnected = await _platformChannel.invokeMethod<bool>('isListenerConnected') ?? false;
      final rawLive = await _platformChannel.invokeMethod<List<dynamic>>('getServiceLogs');
      final rawStats = await _platformChannel.invokeMethod<Map<dynamic, dynamic>>('getReplyStats');
      final rawDbLogs = await _platformChannel.invokeMethod<List<dynamic>>('getReplyLogs', {'limit': 120});

      if (!mounted) return;
      setState(() {
        _isNotificationPermissionGranted = isEnabled;
        _isListenerConnected = isConnected;
        _liveLogs = rawLive?.map((e) => e.toString()).toList() ?? [];
        _stats = rawStats != null ? Map<String, dynamic>.from(rawStats) : {};
        _dbLogs = rawDbLogs?.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList() ?? [];
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchLiveOnly() async {
    try {
      final isConnected = await _platformChannel.invokeMethod<bool>('isListenerConnected') ?? false;
      final rawLive = await _platformChannel.invokeMethod<List<dynamic>>('getServiceLogs');
      if (!mounted) return;
      setState(() {
        _isListenerConnected = isConnected;
        _liveLogs = rawLive?.map((e) => e.toString()).toList() ?? [];
      });
    } catch (_) {}
  }

  Future<void> _clearDbLogs() async {
    final ok = await GlassmorphismModal.showConfirmModal(
      context: context,
      title: 'Hapus Riwayat Balasan?',
      message: 'Semua riwayat balasan permanen & statistik di database SQLite akan dibersihkan.',
      confirmText: 'Hapus',
      confirmColor: IosPalette.iosRed,
      icon: Icons.delete_sweep_rounded,
    );
    if (ok == true) {
      await _platformChannel.invokeMethod('clearReplyLogs');
      await _fetchAll();
    }
  }

  Future<void> _clearLiveLogs() async {
    await _platformChannel.invokeMethod('clearServiceLogs');
    if (mounted) setState(() => _liveLogs.clear());
  }

  Future<void> _reconnectService() async {
    await _platformChannel.invokeMethod('rebindService');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Menyambungkan ulang layanan notifikasi...')),
    );
    await Future.delayed(const Duration(seconds: 1));
    await _fetchAll();
  }

  String _formatTs(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final headerColor = isDark ? AutoResponderPalette.headerDark : AutoResponderPalette.headerLight;
    final bgColor = isDark ? AutoResponderPalette.bgDark : AutoResponderPalette.bgLight;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: headerColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Statistik & Live Monitor',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            tooltip: 'Muat ulang',
            onPressed: _fetchAll,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AutoResponderPalette.accentGreen,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
          tabs: const [
            Tab(text: 'Statistik & Riwayat'),
            Tab(text: 'Live Monitor'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AutoResponderPalette.accentGreen))
          : TabBarView(
              controller: _tabController,
              children: [
                _buildAnalyticsTab(isDark),
                _buildLiveMonitorTab(isDark),
              ],
            ),
    );
  }

  Widget _buildAnalyticsTab(bool isDark) {
    final cardBg = isDark ? AutoResponderPalette.cardDark : AutoResponderPalette.cardLight;
    final borderColor = isDark ? AutoResponderPalette.borderDark : AutoResponderPalette.borderLight;
    final textPrimary = isDark ? Colors.white : const Color(0xFF111815);
    final textSecondary = isDark ? Colors.white60 : Colors.black54;

    final today = (_stats['todayReplies'] as num?)?.toInt() ?? 0;
    final week = (_stats['weekReplies'] as num?)?.toInt() ?? 0;
    final total = (_stats['totalReplies'] as num?)?.toInt() ?? 0;
    final contacts = (_stats['uniqueContacts'] as num?)?.toInt() ?? 0;
    final topRules = (_stats['topRules'] as List<dynamic>? ?? [])
        .whereType<Map>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList();

    return RefreshIndicator(
      color: AutoResponderPalette.accentGreen,
      onRefresh: _fetchAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
        children: [
          // 4 Kartu Statistik Bento
          GridView.count(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.9,
            children: [
              _statTile('Hari Ini', '$today', Icons.today_rounded, AutoResponderPalette.accentGreen, cardBg, borderColor, textPrimary, textSecondary),
              _statTile('7 Hari Terakhir', '$week', Icons.date_range_rounded, IosPalette.iosBlue, cardBg, borderColor, textPrimary, textSecondary),
              _statTile('Total Balasan', '$total', Icons.bolt_rounded, IosPalette.iosOrange, cardBg, borderColor, textPrimary, textSecondary),
              _statTile('Kontak di DB', '$contacts', Icons.storage_rounded, IosPalette.iosTeal, cardBg, borderColor, textPrimary, textSecondary),
            ],
          ),

          if (topRules.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              'Aturan Terpopuler',
              style: TextStyle(color: textPrimary, fontWeight: FontWeight.w700, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: topRules.map((r) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        const Icon(Icons.local_offer_outlined, size: 16, color: AutoResponderPalette.accentGreen),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            (r['trigger'] ?? '*').toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: textPrimary, fontWeight: FontWeight.w600, fontSize: 13.5),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: isDark ? AutoResponderPalette.pillBgDark : AutoResponderPalette.pillBgLight,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${r['count']}×',
                            style: const TextStyle(
                              color: AutoResponderPalette.accentGreen,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],

          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Riwayat Balasan (${_dbLogs.length})',
                  style: TextStyle(color: textPrimary, fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
              if (_dbLogs.isNotEmpty)
                TextButton(
                  onPressed: _clearDbLogs,
                  child: const Text('Hapus Semua', style: TextStyle(color: IosPalette.iosRed, fontWeight: FontWeight.w600)),
                ),
            ],
          ),
          const SizedBox(height: 6),

          if (_dbLogs.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Text(
                'Belum ada riwayat balasan yang tercatat di database SQLite.',
                textAlign: TextAlign.center,
                style: TextStyle(color: textSecondary, fontSize: 13),
              ),
            )
          else
            ..._dbLogs.map((log) {
              final ts = (log['timestampMs'] as num?)?.toInt() ?? 0;
              final sender = (log['sender'] ?? '').toString();
              final incoming = (log['incomingMsg'] ?? '').toString();
              final reply = (log['replyMsg'] ?? '').toString();
              final trigger = (log['ruleTrigger'] ?? '').toString();

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            sender,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: textPrimary, fontWeight: FontWeight.w700, fontSize: 14),
                          ),
                        ),
                        if (trigger.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(right: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: isDark ? AutoResponderPalette.pillBgDark : AutoResponderPalette.pillBgLight,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              trigger,
                              style: const TextStyle(color: AutoResponderPalette.accentGreen, fontSize: 11, fontWeight: FontWeight.w600),
                            ),
                          ),
                        Text(_formatTs(ts), style: TextStyle(color: textSecondary, fontSize: 11.5)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Masuk: $incoming',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: textSecondary, fontSize: 12.5),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Balas: $reply',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: textPrimary, fontSize: 12.8, height: 1.35),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _statTile(
    String label,
    String value,
    IconData icon,
    Color color,
    Color cardBg,
    Color borderColor,
    Color textPrimary,
    Color textSecondary,
  ) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          Text(
            value,
            style: TextStyle(color: textPrimary, fontSize: 22, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveMonitorTab(bool isDark) {
    final cardBg = isDark ? AutoResponderPalette.cardDark : AutoResponderPalette.cardLight;
    final borderColor = isDark ? AutoResponderPalette.borderDark : AutoResponderPalette.borderLight;
    final textPrimary = isDark ? Colors.white : const Color(0xFF111815);
    final textSecondary = isDark ? Colors.white60 : Colors.black54;

    return Column(
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(14, 14, 14, 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Icon(
                _isListenerConnected ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
                color: _isListenerConnected ? AutoResponderPalette.accentGreen : IosPalette.iosOrange,
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isListenerConnected ? 'Listener Terhubung 24 Jam' : 'Listener Belum Terhubung',
                      style: TextStyle(color: textPrimary, fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    Text(
                      _isNotificationPermissionGranted ? 'Izin Akses Notifikasi Aktif' : 'Izin Notifikasi Belum Diberikan',
                      style: TextStyle(color: textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: _reconnectService,
                child: const Text('Pulihkan', style: TextStyle(color: AutoResponderPalette.accentGreen, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Log Real-Time (${_liveLogs.length})', style: TextStyle(color: textPrimary, fontWeight: FontWeight.w700)),
              TextButton(
                onPressed: _clearLiveLogs,
                child: const Text('Bersihkan', style: TextStyle(color: IosPalette.iosRed)),
              ),
            ],
          ),
        ),
        Expanded(
          child: _liveLogs.isEmpty
              ? Center(
                  child: Text(
                    'Menunggu notifikasi WhatsApp / Telegram masuk...',
                    style: TextStyle(color: textSecondary, fontSize: 13),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                  itemCount: _liveLogs.length,
                  itemBuilder: (_, idx) {
                    final line = _liveLogs[_liveLogs.length - 1 - idx];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        line,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.8,
                          color: isDark ? Colors.white70 : Colors.black87,
                          height: 1.35,
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
