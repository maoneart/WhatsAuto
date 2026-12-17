class KeywordReply {
  String id;
  String incomingKeywords; // Contoh: "!laporan", "harga, biaya", "*"
  String replyMessage; // Contoh: "Halo {{nama}}, silakan pilih menu..."
  bool isExactMatch; // Kompatibilitas lama: true = exact, false = contains
  String matchType; // 'exact', 'contains', 'regex', 'all'
  bool isEnabled; // Aktif / non-aktif
  bool useMenuReply; // Kompatibilitas lama: Menu Balas Proyek
  bool useAiReply; // Opsi balasan: ChatGPT / AI
  bool useWebhook; // Opsi balasan: Web Server / Webhook
  bool useGoogleSheets; // Opsi balasan: Google Sheets
  bool sendEmailNotification; // Pemberitahuan Balasan: Kirim Email
  String? targetMenuProjectId; // ID proyek menu lama (jika ada)
  List<String> extraReplies; // Balasan tambahan ke-2, ke-3, dst. (kirim multi-chat dalam 1 perintah)
  List<KeywordReply> subRules; // Aturan lanjutan bercabang multi-level (ala AutoResponder)

  KeywordReply({
    required this.id,
    required this.incomingKeywords,
    required this.replyMessage,
    this.isExactMatch = true,
    String? matchType,
    this.isEnabled = true,
    this.useMenuReply = false,
    this.useAiReply = false,
    this.useWebhook = false,
    this.useGoogleSheets = false,
    this.sendEmailNotification = false,
    this.targetMenuProjectId,
    List<String>? extraReplies,
    List<KeywordReply>? subRules,
  })  : matchType = matchType ??
            (incomingKeywords.trim() == '*'
                ? 'all'
                : (isExactMatch ? 'exact' : 'contains')),
        extraReplies = extraReplies ?? [],
        subRules = subRules ?? [];

  int get activeSubRulesCount => subRules.where((r) => r.isEnabled).length;

  List<String> get allReplies => [
        if (replyMessage.trim().isNotEmpty) replyMessage.trim(),
        ...extraReplies.map((e) => e.trim()).where((e) => e.isNotEmpty),
      ];

  Map<String, dynamic> toJson() => {
        'id': id,
        'incomingKeywords': incomingKeywords,
        'replyMessage': replyMessage,
        'isExactMatch': matchType == 'exact',
        'matchType': matchType,
        'isEnabled': isEnabled,
        'useMenuReply': useMenuReply,
        'useAiReply': useAiReply,
        'useWebhook': useWebhook,
        'useGoogleSheets': useGoogleSheets,
        'sendEmailNotification': sendEmailNotification,
        if (targetMenuProjectId != null) 'targetMenuProjectId': targetMenuProjectId,
        if (extraReplies.isNotEmpty) 'extraReplies': extraReplies,
        if (subRules.isNotEmpty) 'subRules': subRules.map((s) => s.toJson()).toList(),
      };

  factory KeywordReply.fromJson(Map<String, dynamic> json) {
    final rawKeywords = (json['incomingKeywords'] ?? '').toString();
    final exact = json['isExactMatch'] ?? true;
    final rawMatchType = json['matchType']?.toString();
    final resolvedMatchType = (rawMatchType != null && rawMatchType.isNotEmpty)
        ? rawMatchType
        : (rawKeywords.trim() == '*' ? 'all' : (exact ? 'exact' : 'contains'));

    final rawExtras = json['extraReplies'] as List<dynamic>?;
    final parsedExtras = rawExtras != null
        ? rawExtras.map((e) => e.toString()).where((e) => e.trim().isNotEmpty).toList()
        : <String>[];

    final rawSubs = json['subRules'] as List<dynamic>?;
    final parsedSubs = rawSubs != null
        ? rawSubs
            .whereType<Map>()
            .map((m) => KeywordReply.fromJson(Map<String, dynamic>.from(m)))
            .toList()
        : <KeywordReply>[];

    return KeywordReply(
      id: (json['id'] ?? '').toString(),
      incomingKeywords: rawKeywords,
      replyMessage: (json['replyMessage'] ?? '').toString(),
      isExactMatch: resolvedMatchType == 'exact',
      matchType: resolvedMatchType,
      isEnabled: json['isEnabled'] ?? true,
      useMenuReply: json['useMenuReply'] ?? false,
      useAiReply: json['useAiReply'] ?? false,
      useWebhook: json['useWebhook'] ?? false,
      useGoogleSheets: json['useGoogleSheets'] ?? false,
      sendEmailNotification: json['sendEmailNotification'] ?? false,
      targetMenuProjectId: json['targetMenuProjectId']?.toString(),
      extraReplies: parsedExtras,
      subRules: parsedSubs,
    );
  }
}
