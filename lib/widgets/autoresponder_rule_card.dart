import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../models/keyword_reply.dart';

class AutoResponderPalette {
  static const Color headerDark = Color(0xFF0A5C3B);
  static const Color headerLight = Color(0xFF0E7A4E);
  static const Color bgDark = Color(0xFF050807);
  static const Color bgLight = Color(0xFFF2F5F3);
  static const Color cardDark = Color(0xFF111815);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color borderDark = Color(0xFF23332B);
  static const Color borderLight = Color(0xFFD9E3DD);
  static const Color accentGreen = Color(0xFF39D353);
  static const Color pillBgDark = Color(0xFF193526);
  static const Color pillBgLight = Color(0xFFE3F5EA);
}

class AutoResponderRuleCard extends StatelessWidget {
  final KeywordReply rule;
  final VoidCallback onTap;
  final VoidCallback onOpenSubRules;
  final ValueChanged<bool> onToggle;
  final VoidCallback? onLongPress;
  final VoidCallback? onQuickTest;
  final Widget? dragHandle;
  final bool isDark;

  const AutoResponderRuleCard({
    super.key,
    required this.rule,
    required this.onTap,
    required this.onOpenSubRules,
    required this.onToggle,
    this.onLongPress,
    this.onQuickTest,
    this.dragHandle,
    this.isDark = true,
  });

  List<InlineSpan> _buildReplySpans(String text, Color textColor, Color chipBg) {
    final regex = RegExp(r'(\{\{[^}]+\}\}|%[a-zA-Z0-9_]+%)');
    final spans = <InlineSpan>[];
    int lastEnd = 0;
    for (final m in regex.allMatches(text)) {
      if (m.start > lastEnd) {
        spans.add(TextSpan(text: text.substring(lastEnd, m.start)));
      }
      final tag = m.group(0)!;
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: chipBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              tag,
              style: TextStyle(
                color: textColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      );
      lastEnd = m.end;
    }
    if (lastEnd < text.length) {
      spans.add(TextSpan(text: text.substring(lastEnd)));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? AutoResponderPalette.cardDark : AutoResponderPalette.cardLight;
    final borderColor = rule.isEnabled
        ? (isDark ? AutoResponderPalette.borderDark : AutoResponderPalette.borderLight)
        : (isDark ? Colors.white12 : Colors.black12);
    final titleColor = isDark ? Colors.white : const Color(0xFF111815);
    final bodyColor = isDark ? const Color(0xFFB5C2BC) : const Color(0xFF475750);
    final iconColor = isDark ? const Color(0xFF7D9187) : const Color(0xFF6B7F75);
    final pillBg = isDark ? AutoResponderPalette.pillBgDark : AutoResponderPalette.pillBgLight;
    final chipBg = isDark ? const Color(0xFF24302A) : const Color(0xFFE7EFEA);

    final triggerLabel = rule.matchType == 'all' || rule.incomingKeywords.trim() == '*'
        ? 'Semua pesan (*)'
        : rule.incomingKeywords.trim();

    String replyPreview;
    if (rule.replySource == 'ignore') {
      replyPreview = '🚫 Jangan balas pesan ini';
    } else if (rule.replySource == 'webhook' || rule.useWebhook) {
      replyPreview = '🌐 Server web / Webhook';
    } else if (rule.replySource == 'sheets' || rule.useGoogleSheets) {
      replyPreview = '📊 Cari balasan di Google Sheets';
    } else if (rule.replySource == 'chatgpt') {
      replyPreview = '✨ Balasan otomatis oleh ChatGPT';
    } else if (rule.replySource == 'gemini' || rule.useAiReply) {
      replyPreview = '✨ Balasan otomatis oleh Gemini';
    } else if (rule.replyMessage.trim().isNotEmpty) {
      replyPreview = rule.replyMessage.trim();
    } else if (rule.extraReplies.isNotEmpty) {
      replyPreview = rule.extraReplies.first.trim();
    } else {
      replyPreview = '(Belum ada teks balasan)';
    }

    final totalReplies = rule.allReplies.length;
    final subCount = rule.subRules.length;

    return Opacity(
      opacity: rule.isEnabled ? 1.0 : 0.62,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: borderColor,
                width: rule.isEnabled ? 1.1 : 1.0,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Kiri: Pemicu + Preview Balasan
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(Icons.chat_bubble_outline_rounded, size: 16, color: iconColor),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              triggerLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: titleColor,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(Icons.reply_rounded, size: 16, color: iconColor),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: RichText(
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                              text: TextSpan(
                                style: TextStyle(
                                  color: bodyColor,
                                  fontSize: 13.5,
                                  height: 1.38,
                                ),
                                children: _buildReplySpans(replyPreview, titleColor, chipBg),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (totalReplies > 1 || rule.matchType == 'regex') ...[
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.only(left: 25),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              if (totalReplies > 1)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: pillBg,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    rule.multiReplyMode == 'random'
                                        ? '$totalReplies balasan (acak)'
                                        : '$totalReplies balasan berurutan',
                                    style: const TextStyle(
                                      color: AutoResponderPalette.accentGreen,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              if (rule.matchType == 'regex')
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: chipBg,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'RegEx',
                                    style: TextStyle(
                                      color: bodyColor,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(width: 10),

                // Kanan: Pill Cabang (N >) + Switch ON/OFF (persis Screenshot 1)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: onOpenSubRules,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: pillBg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$subCount',
                              style: const TextStyle(
                                color: AutoResponderPalette.accentGreen,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(width: 3),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: AutoResponderPalette.accentGreen,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (onQuickTest != null) ...[
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: onQuickTest,
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.all(5),
                          child: Icon(Icons.send_rounded, size: 17, color: iconColor),
                        ),
                      ),
                    ],
                    if (dragHandle != null) ...[
                      const SizedBox(width: 2),
                      dragHandle!,
                    ],
                    const SizedBox(width: 4),
                    Transform.scale(
                      scale: 0.86,
                      child: CupertinoSwitch(
                        value: rule.isEnabled,
                        activeTrackColor: AutoResponderPalette.accentGreen,
                        onChanged: onToggle,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
