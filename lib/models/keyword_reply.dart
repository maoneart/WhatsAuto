class KeywordReply {
  String id;
  String incomingKeywords; // Contoh: "!laporan", "harga, biaya", "*"
  String replyMessage; // Contoh: "Halo {{nama}}, silakan pilih menu..."
  bool isExactMatch; // Kompatibilitas lama: true = exact, false = contains
  String matchType; // 'exact', 'contains', 'regex', 'all'
  bool isEnabled; // Aktif / non-aktif
  bool useMenuReply; // Kompatibilitas lama: Menu Balas Proyek
  bool useAiReply; // Opsi balasan: ChatGPT / Gemini AI
  bool useWebhook; // Opsi balasan: Web Server / Webhook
  bool useGoogleSheets; // Opsi balasan: Google Sheets
  String replySource; // 'text', 'chatgpt', 'gemini', 'sheets', 'webhook', 'ignore'
  String targetScope; // 'all', 'individual', 'group'
  List<String> specificContacts; // Kontak tertentu (kosong = semua orang)
  List<String> ignoredContacts; // Kontak yang diabaikan (tidak pernah dibalas aturan ini)
  bool scheduleEnabled; // Hanya jika: Kapan (jadwal jam khusus per aturan)
  String scheduleStart; // 'HH:mm'
  String scheduleEnd; // 'HH:mm'
  int delaySeconds; // Hanya jika: Penundaan (detik)
  int cooldownMinutes; // Hanya jika: Jeda setelah membalas (menit)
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
    String? replySource,
    this.targetScope = 'all',
    List<String>? specificContacts,
    List<String>? ignoredContacts,
    this.scheduleEnabled = false,
    this.scheduleStart = '08:00',
    this.scheduleEnd = '17:00',
    this.delaySeconds = 0,
    this.cooldownMinutes = 0,
    this.sendEmailNotification = false,
    this.targetMenuProjectId,
    List<String>? extraReplies,
    List<KeywordReply>? subRules,
  })  : matchType = matchType ??
            (incomingKeywords.trim() == '*'
                ? 'all'
                : (isExactMatch ? 'exact' : 'contains')),
        replySource = replySource ??
            (useWebhook
                ? 'webhook'
                : (useGoogleSheets
                    ? 'sheets'
                    : (useAiReply ? 'gemini' : 'text'))),
        specificContacts = specificContacts ?? [],
        ignoredContacts = ignoredContacts ?? [],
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
        'useAiReply': useAiReply || replySource == 'chatgpt' || replySource == 'gemini',
        'useWebhook': useWebhook || replySource == 'webhook',
        'useGoogleSheets': useGoogleSheets || replySource == 'sheets',
        'replySource': replySource,
        'targetScope': targetScope,
        if (specificContacts.isNotEmpty) 'specificContacts': specificContacts,
        if (ignoredContacts.isNotEmpty) 'ignoredContacts': ignoredContacts,
        'scheduleEnabled': scheduleEnabled,
        'scheduleStart': scheduleStart,
        'scheduleEnd': scheduleEnd,
        'delaySeconds': delaySeconds,
        'cooldownMinutes': cooldownMinutes,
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
      replySource: json['replySource']?.toString(),
      targetScope: (json['targetScope'] ?? 'all').toString(),
      specificContacts: (json['specificContacts'] as List<dynamic>?)
              ?.map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList() ??
          [],
      ignoredContacts: (json['ignoredContacts'] as List<dynamic>?)
              ?.map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList() ??
          [],
      scheduleEnabled: json['scheduleEnabled'] ?? false,
      scheduleStart: (json['scheduleStart'] ?? '08:00').toString(),
      scheduleEnd: (json['scheduleEnd'] ?? '17:00').toString(),
      delaySeconds: (json['delaySeconds'] as num?)?.toInt() ?? 0,
      cooldownMinutes: (json['cooldownMinutes'] as num?)?.toInt() ?? 0,
      sendEmailNotification: json['sendEmailNotification'] ?? false,
      targetMenuProjectId: json['targetMenuProjectId']?.toString(),
      extraReplies: parsedExtras,
      subRules: parsedSubs,
    );
  }
}
