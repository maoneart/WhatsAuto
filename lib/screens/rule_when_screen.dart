import 'package:flutter/material.dart';
import '../widgets/autoresponder_rule_card.dart';

class RuleWhenResult {
  final bool scheduleEnabled;
  final bool scheduleAllDay;
  final List<int> scheduleDays;
  final String scheduleStart;
  final String scheduleEnd;
  final List<String> phoneStates;

  RuleWhenResult({
    required this.scheduleEnabled,
    required this.scheduleAllDay,
    required this.scheduleDays,
    required this.scheduleStart,
    required this.scheduleEnd,
    required this.phoneStates,
  });
}

class RuleWhenScreen extends StatefulWidget {
  final String ruleTitle;
  final bool initialEnabled;
  final bool initialAllDay;
  final List<int> initialDays;
  final String initialStart;
  final String initialEnd;
  final List<String> initialPhoneStates;

  const RuleWhenScreen({
    super.key,
    required this.ruleTitle,
    required this.initialEnabled,
    required this.initialAllDay,
    required this.initialDays,
    required this.initialStart,
    required this.initialEnd,
    required this.initialPhoneStates,
  });

  @override
  State<RuleWhenScreen> createState() => _RuleWhenScreenState();
}

class _RuleWhenScreenState extends State<RuleWhenScreen> {
  late bool _enabled;
  late bool _allDay;
  late List<int> _days;
  late String _start;
  late String _end;
  late Set<String> _phoneStates;

  static const _dayLabels = [
    {'id': 1, 'label': 'S'}, // Senin
    {'id': 2, 'label': 'S'}, // Selasa
    {'id': 3, 'label': 'R'}, // Rabu
    {'id': 4, 'label': 'K'}, // Kamis
    {'id': 5, 'label': 'J'}, // Jumat
    {'id': 6, 'label': 'S'}, // Sabtu
    {'id': 7, 'label': 'M'}, // Minggu
  ];

  static const _stateOptions = [
    {'id': 'locked', 'label': 'Terkunci atau layar mati'},
    {'id': 'charging', 'label': 'Mengisi daya'},
    {'id': 'silent', 'label': 'Senyap'},
    {'id': 'dnd', 'label': 'Jangan Ganggu'},
  ];

  @override
  void initState() {
    super.initState();
    _enabled = widget.initialEnabled;
    _allDay = widget.initialAllDay;
    _days = List<int>.from(widget.initialDays.isEmpty ? [1, 2, 3, 4, 5] : widget.initialDays);
    _start = widget.initialStart;
    _end = widget.initialEnd;
    _phoneStates = Set<String>.from(widget.initialPhoneStates);
  }

  TimeOfDay _parseTod(String hhmm) {
    final parts = hhmm.split(':');
    final h = int.tryParse(parts.isNotEmpty ? parts[0] : '9') ?? 9;
    final m = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
    return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
  }

  String _fmtTod(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  void _done() {
    _days.sort();
    Navigator.of(context).pop(
      RuleWhenResult(
        scheduleEnabled: _enabled,
        scheduleAllDay: _allDay,
        scheduleDays: _days,
        scheduleStart: _start,
        scheduleEnd: _end,
        phoneStates: _phoneStates.toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final headerColor = isDark ? AutoResponderPalette.headerDark : AutoResponderPalette.headerLight;
    final cardBg = isDark ? const Color(0xFF040706) : Colors.white;
    final subCardBg = isDark ? const Color(0xFF111815) : const Color(0xFFF3F6F4);
    final borderColor = isDark ? AutoResponderPalette.borderDark : AutoResponderPalette.borderLight;
    final textPrimary = isDark ? Colors.white : const Color(0xFF111815);
    final textSecondary = isDark ? Colors.white60 : Colors.black54;

    return Scaffold(
      backgroundColor: headerColor,
      appBar: AppBar(
        backgroundColor: headerColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: _done,
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Kapan',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
            ),
            Text(
              widget.ruleTitle,
              style: TextStyle(color: Colors.white.withOpacity(0.75), fontSize: 12.5),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: ElevatedButton(
                onPressed: _done,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AutoResponderPalette.accentGreen,
                  foregroundColor: const Color(0xFF062112),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                ),
                child: const Text('Selesai', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Segmented Tab: Selalu | Atur waktu (persis Screenshot 214015 & 214019)
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(color: subCardBg, borderRadius: BorderRadius.circular(14)),
                  child: Row(
                    children: [
                      Expanded(
                        child: _segBtn('Selalu', !_enabled, isDark, () => setState(() => _enabled = false)),
                      ),
                      Expanded(
                        child: _segBtn('Atur waktu', _enabled, isDark, () => setState(() => _enabled = true)),
                      ),
                    ],
                  ),
                ),

                if (_enabled) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: subCardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Pill Sepanjang hari
                        InkWell(
                          onTap: () => setState(() => _allDay = !_allDay),
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: _allDay
                                  ? (isDark ? const Color(0xFF0E4A31) : AutoResponderPalette.headerLight)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: _allDay ? AutoResponderPalette.accentGreen : borderColor,
                              ),
                            ),
                            child: Text(
                              'Sepanjang hari',
                              style: TextStyle(
                                color: _allDay ? Colors.white : textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // 7 Lingkaran Hari S S R K J S M (persis Screenshot 214019)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: _dayLabels.map((d) {
                            final id = d['id'] as int;
                            final active = _days.contains(id);
                            return InkWell(
                              onTap: () {
                                setState(() {
                                  if (active) {
                                    if (_days.length > 1) _days.remove(id);
                                  } else {
                                    _days.add(id);
                                  }
                                });
                              },
                              borderRadius: BorderRadius.circular(22),
                              child: Container(
                                width: 38,
                                height: 38,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: active
                                      ? (isDark ? const Color(0xFF0E5E3D) : AutoResponderPalette.headerLight)
                                      : Colors.transparent,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: active ? AutoResponderPalette.accentGreen : borderColor,
                                  ),
                                ),
                                child: Text(
                                  d['label'] as String,
                                  style: TextStyle(
                                    color: active ? Colors.white : textSecondary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),

                        if (!_allDay) ...[
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              _timeBox(
                                text: _start.replaceAll(':', '.'),
                                cardBg: cardBg,
                                borderColor: borderColor,
                                textPrimary: textPrimary,
                                onTap: () async {
                                  final t = await showTimePicker(context: context, initialTime: _parseTod(_start));
                                  if (t != null) setState(() => _start = _fmtTod(t));
                                },
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                child: Text('–', style: TextStyle(color: textSecondary, fontSize: 18)),
                              ),
                              _timeBox(
                                text: _end.replaceAll(':', '.'),
                                cardBg: cardBg,
                                borderColor: borderColor,
                                textPrimary: textPrimary,
                                onTap: () async {
                                  final t = await showTimePicker(context: context, initialTime: _parseTod(_end));
                                  if (t != null) setState(() => _end = _fmtTod(t));
                                },
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 18),
                Divider(height: 1, color: borderColor),
                const SizedBox(height: 16),

                // Hanya saat ponsel dalam keadaan ini (persis Screenshot 214015 & 214019)
                Text(
                  'Hanya saat ponsel dalam keadaan ini',
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 10,
                  children: _stateOptions.map((opt) {
                    final id = opt['id']!;
                    final selected = _phoneStates.contains(id);
                    return InkWell(
                      onTap: () {
                        setState(() {
                          if (selected) {
                            _phoneStates.remove(id);
                          } else {
                            _phoneStates.add(id);
                          }
                        });
                      },
                      borderRadius: BorderRadius.circular(22),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: selected
                              ? (isDark ? const Color(0xFF0E5E3D) : AutoResponderPalette.headerLight)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: selected ? AutoResponderPalette.accentGreen : borderColor,
                            width: selected ? 1.4 : 1.0,
                          ),
                        ),
                        child: Text(
                          opt['label']!,
                          style: TextStyle(
                            color: selected ? Colors.white : textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Text(
                  'Jika beberapa dipilih, semuanya harus terpenuhi. Jika tidak ada yang dipilih, keadaan ponsel tidak berpengaruh.',
                  style: TextStyle(color: textSecondary, fontSize: 12.2, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _segBtn(String label, bool selected, bool isDark, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? const Color(0xFF0E4A31) : AutoResponderPalette.headerLight)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : (isDark ? Colors.white60 : Colors.black54),
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            fontSize: 13.5,
          ),
        ),
      ),
    );
  }

  Widget _timeBox({
    required String text,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: textPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
      ),
    );
  }
}
