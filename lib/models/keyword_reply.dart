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
  String aiApiKey; // Kunci API khusus aturan (ChatGPT / Gemini)
  String aiModel; // Model AI khusus aturan (misal: gpt-4o-mini, gemini-2.5-flash)
  String aiPrompt; // Prompt instruksi khusus aturan
  String webhookUrl; // URL Server web khusus aturan (opsional, fallback ke global)
  String sheetTemplate; // Templat balasan Google Sheets (default: %sheet_result%)
  String sheetId; // ID atau URL Spreadsheet
  String sheetName; // Nama tab sheet (mis. Pesanan)
  String sheetMatchCol; // Kolom pencocokan (mis. A)
  String sheetReplyCol; // Kolom balasan (mis. B)
  String sheetSearchValue; // Nilai pencarian (default: %message%)
  String sheetMatchType; // 'exact', 'pattern', 'similarity'
  bool sheetReverseMatch; // Balik arah pencocokan
  String sheetFallbackReply; // Balasan cadangan jika tidak ditemukan
  String targetScope; // 'all', 'individual', 'group'
  List<String> specificContacts; // Kontak tertentu (kosong = semua orang)
  List<String> ignoredContacts; // Kontak yang diabaikan (tidak pernah dibalas aturan ini)
  bool scheduleEnabled; // Hanya jika: Kapan (jadwal jam khusus per aturan)
  bool scheduleAllDay; // Sepanjang hari
  List<int> scheduleDays; // 1=Sen .. 7=Min
  String scheduleStart; // 'HH:mm'
  String scheduleEnd; // 'HH:mm'
  List<String> phoneStates; // 'locked', 'charging', 'silent', 'dnd'
  int delaySeconds; // Hanya jika: Penundaan (detik)
  int cooldownMinutes; // Hanya jika: Jeda setelah membalas (menit)
  String? jumpToRulePath; // Loncat ke aturan (path id seperti "ruleId" atau "ruleId/subId")
  bool sendEmailNotification; // Pemberitahuan Balasan: Kirim Email
  String? targetMenuProjectId; // ID proyek menu lama (jika ada)
  List<String> extraReplies; // Balasan tambahan ke-2, ke-3, dst. (kirim multi-chat dalam 1 perintah)
  String multiReplyMode; // 'all' (kirim semua berurutan) | 'random' (kirim 1 secara acak)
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
    this.aiApiKey = '',
    this.aiModel = '',
    this.aiPrompt = '',
    this.webhookUrl = '',
    this.sheetTemplate = '%sheet_result%',
    this.sheetId = '',
    this.sheetName = '',
    this.sheetMatchCol = 'A',
    this.sheetReplyCol = 'B',
    this.sheetSearchValue = '%message%',
    this.sheetMatchType = 'exact',
    this.sheetReverseMatch = false,
    this.sheetFallbackReply = '',
    this.targetScope = 'all',
    List<String>? specificContacts,
    List<String>? ignoredContacts,
    this.scheduleEnabled = false,
    this.scheduleAllDay = false,
    List<int>? scheduleDays,
    this.scheduleStart = '09:00',
    this.scheduleEnd = '17:00',
    List<String>? phoneStates,
    this.delaySeconds = 0,
    this.cooldownMinutes = 0,
    this.jumpToRulePath,
    this.sendEmailNotification = false,
    this.targetMenuProjectId,
    List<String>? extraReplies,
    this.multiReplyMode = 'all',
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
        scheduleDays = scheduleDays ?? [1, 2, 3, 4, 5],
        phoneStates = phoneStates ?? [],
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
        if (aiApiKey.isNotEmpty) 'aiApiKey': aiApiKey,
        if (aiModel.isNotEmpty) 'aiModel': aiModel,
        if (aiPrompt.isNotEmpty) 'aiPrompt': aiPrompt,
        if (webhookUrl.isNotEmpty) 'webhookUrl': webhookUrl,
        if (sheetTemplate.isNotEmpty) 'sheetTemplate': sheetTemplate,
        if (sheetId.isNotEmpty) 'sheetId': sheetId,
        if (sheetName.isNotEmpty) 'sheetName': sheetName,
        'sheetMatchCol': sheetMatchCol,
        'sheetReplyCol': sheetReplyCol,
        'sheetSearchValue': sheetSearchValue,
        'sheetMatchType': sheetMatchType,
        'sheetReverseMatch': sheetReverseMatch,
        if (sheetFallbackReply.isNotEmpty) 'sheetFallbackReply': sheetFallbackReply,
        'targetScope': targetScope,
        if (specificContacts.isNotEmpty) 'specificContacts': specificContacts,
        if (ignoredContacts.isNotEmpty) 'ignoredContacts': ignoredContacts,
        'scheduleEnabled': scheduleEnabled,
        'scheduleAllDay': scheduleAllDay,
        'scheduleDays': scheduleDays,
        'scheduleStart': scheduleStart,
        'scheduleEnd': scheduleEnd,
        if (phoneStates.isNotEmpty) 'phoneStates': phoneStates,
        'delaySeconds': delaySeconds,
        'cooldownMinutes': cooldownMinutes,
        if (jumpToRulePath != null && jumpToRulePath!.isNotEmpty) 'jumpToRulePath': jumpToRulePath,
        'sendEmailNotification': sendEmailNotification,
        if (targetMenuProjectId != null) 'targetMenuProjectId': targetMenuProjectId,
        if (extraReplies.isNotEmpty) 'extraReplies': extraReplies,
        'multiReplyMode': multiReplyMode,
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
      aiApiKey: (json['aiApiKey'] ?? '').toString(),
      aiModel: (json['aiModel'] ?? '').toString(),
      aiPrompt: (json['aiPrompt'] ?? '').toString(),
      webhookUrl: (json['webhookUrl'] ?? '').toString(),
      sheetTemplate: (json['sheetTemplate'] ?? '%sheet_result%').toString(),
      sheetId: (json['sheetId'] ?? '').toString(),
      sheetName: (json['sheetName'] ?? '').toString(),
      sheetMatchCol: (json['sheetMatchCol'] ?? 'A').toString(),
      sheetReplyCol: (json['sheetReplyCol'] ?? 'B').toString(),
      sheetSearchValue: (json['sheetSearchValue'] ?? '%message%').toString(),
      sheetMatchType: (json['sheetMatchType'] ?? 'exact').toString(),
      sheetReverseMatch: json['sheetReverseMatch'] ?? false,
      sheetFallbackReply: (json['sheetFallbackReply'] ?? '').toString(),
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
      scheduleAllDay: json['scheduleAllDay'] ?? false,
      scheduleDays: (json['scheduleDays'] as List<dynamic>?)
              ?.map((e) => int.tryParse(e.toString()) ?? 0)
              .where((d) => d >= 1 && d <= 7)
              .toList() ??
          [1, 2, 3, 4, 5],
      scheduleStart: (json['scheduleStart'] ?? '09:00').toString(),
      scheduleEnd: (json['scheduleEnd'] ?? '17:00').toString(),
      phoneStates: (json['phoneStates'] as List<dynamic>?)
              ?.map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList() ??
          [],
      delaySeconds: (json['delaySeconds'] as num?)?.toInt() ?? 0,
      cooldownMinutes: (json['cooldownMinutes'] as num?)?.toInt() ?? 0,
      jumpToRulePath: json['jumpToRulePath']?.toString(),
      sendEmailNotification: json['sendEmailNotification'] ?? false,
      targetMenuProjectId: json['targetMenuProjectId']?.toString(),
      extraReplies: parsedExtras,
      multiReplyMode: (json['multiReplyMode'] ?? 'all').toString(),
      subRules: parsedSubs,
    );
  }
}
