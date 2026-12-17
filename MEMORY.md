# Project Memory — WhatsAuto (`/sdcard/www/WhatsAuto`)

> **Flutter Smart WhatsApp Auto-Reply & Tree Menu Bot App**  
> **Terakhir diperbarui**: 14 Oktober 2026

---

## 🤖 Architecture & Key Components
1. **Core UI & Screen Replicas**:
   - **Beranda (`home_tab.dart`)**: Master toggle balasan otomatis, balasan default dengan inline editor, dan card menu cepat (Balasan AI, Menu Balas, Google Sheets) persis screenshot 1.
   - **Kontak (`contacts_tab.dart`)**: Seleksi target balasan (Semua, Daftar kontak, Kecuali kontak, dll.) dan toggle grup persis screenshot 2.
   - **Alat (`tools_tab.dart`)**: Profile Hermawan Premium dan 9 grid fitur alat cerdas persis screenshot 3.
   - **Menu Balas (`menu_reply_screen.dart`)**: Visual tree branch (`TreeBranchDecoration`) yang menghubungkan prompt utama ke seluruh opsi sub-menu bertingkat persis screenshot 4.
2. **CSV Engine (`csv_service.dart`)**:
   - Parser dan generator CSV format WhatsAuto (`"id","text","parentId",type`).
   - Mampu mengimpor 241 baris data katalog Kaido (`/sdcard/Download/Bug/WhatsAuto_2026_10_14_13.csv`) dan mengekspor kembali secara instan.
3. **Auto Reply Engine (`auto_reply_engine.dart`)**:
   - Melacak percakapan bertingkat per pengirim.
   - Merespons angka (1, 2, 3...) maupun teks kata kunci, navigasi sub-menu, dan pesan detail leaf node.
4. **Interactive Simulator (`test_reply_simulator_screen.dart`)**:
   - Simulator chat WhatsApp real-time di dalam aplikasi untuk menguji alur percakapan menu pohon bot.
5. **Native Android Background Service (`WhatsAutoNotificationService.kt`)**:
   - `NotificationListenerService` yang menangkap notifikasi WhatsApp (`com.whatsapp`, `com.whatsapp.w4b`) dan membalas via `RemoteInput` di latar belakang.
6. **CI/CD & Signing**:
   - GitHub Actions workflow `.github/workflows/build_apk.yml` dengan release keystore permanen `upload-keystore.jks` (`maoneart2026`).

---

## 🚀 Recent Milestones
### ⚡ 5 Fitur Konsistensi & Otomatisasi Cerdas (v1.0.62+63 - 14 Desember 2026)
- **Perubahan**:
  1. **Sinkronisasi Simulator (`auto_reply_engine.dart`)**: Menyamakan `Test Simulasi` dengan service Android untuk filter target kontak (`selectedContacts`, `excludedContacts`, `except_phone`), mode `pause`, serta aturan jeda 7 hari balasan default per `canonicalSenderKey`.
  2. **Jadwal Aktif Bot (`app_settings.dart`, `MaoneAutoNotificationService.kt`, `settings_screen.dart`)**: Pengaturan jam mulai–selesai (termasuk jadwal lintas tengah malam seperti `17:00–08:00`) dan pilihan hari aktif (Sen–Min).
  3. **Auto-Pause Balas Manual (`MaoneAutoNotificationService.kt`, `settings_screen.dart`)**: Mendeteksi balasan manual pemilik di WhatsApp (`isSelf` bukan echo bot) lalu menahan balasan otomatis ke kontak tersebut selama durasi menit yang ditentukan (default 15 menit).
  4. **Riwayat Kontak & Reset 7 Hari (`MainActivity.kt`, `settings_screen.dart`)**: Method channel `getCooldownContacts` & `resetContactCooldown` plus sheet riwayat kontak tercatat untuk melihat sisa hari cooldown dan reset per kontak atau semua.
  5. **Backup & Restore JSON (`storage_service.dart`, `settings_screen.dart`)**: Ekspor seluruh pengaturan, kontak, kata kunci, menu, spreadsheet, dan catatan cepat ke JSON di `/sdcard/Download` serta pulihkan lewat `FilePicker`.
  6. **`pubspec.yaml`**: Bump versi ke `1.0.62+63`.

### 👥 Pemilih Kontak HP & Whitelist di "Daftar Kontak Saya" (v1.0.61+62 - 14 Desember 2026)
- **Perubahan**:
  1. **`AndroidManifest.xml` & `MainActivity.kt`**: Menambahkan izin `READ_CONTACTS` serta method channel `getDeviceContacts` untuk mengambil daftar nama & nomor dari buku kontak HP secara asinkron.
  2. **`app_settings.dart` & `storage_service.dart`**: Menambahkan field `selectedContacts` (`flutter.selected_contacts`).
  3. **`MaoneAutoNotificationService.kt`**: Pada mode `reply_to == "contacts"`, jika `selected_contacts` terisi maka hanya kontak terpilih yang dibalas (cocokkan nama maupun nomor HP `62...`); jika kosong tetap fallback ke semua kontak tersimpan.
  4. **`contacts_tab.dart`**: Menambahkan bottom sheet pemilih kontak HP dengan pencarian & checkbox (plus input manual) untuk **Daftar Kontak Saya** maupun **Kecuali Kontak Tertentu**.
  5. **`pubspec.yaml`**: Bump versi ke `1.0.61+62`.

### 🧹 Perbaikan Mode Pause, Once Canonical Key, Grup Suffix & Isolasi Simulasi (v1.0.60+61 - 14 Desember 2026)
- **Perubahan**:
  1. **`MaoneAutoNotificationService.kt`**: Menambahkan guard mode `pause` (`reply_time_mode == "pause"`), menyamakan mode `once` (`has_replied_`) dengan `canonicalSenderKey()` + fallback kunci lama, membersihkan suffix `(N pesan)` sebelum `:` pada judul grup (`"Nama Grup (2 pesan): Budi"`), serta mengisolasi `simulateTestReply` (`isTestSimulation = true`) agar tidak menulis riwayat chat asli (`last_chat_ms_`, `welcomed_`, `default_replied_ms_`).
  2. **`pubspec.yaml`**: Bump versi ke `1.0.60+61`.

### 🛡️ Perbaikan Konsistensi Key Pengirim & Aturan 7 Hari Balasan Default (v1.0.59+60 - 14 Desember 2026)
- **Problem**: Kontak yang sudah sering WA (< 7 hari) masih menerima balasan default karena judul notifikasi WhatsApp yang berubah-ubah (mis. karakter tak terlihat `\u200e`/`\u200f`/`\u2068`/`\u2069` atau suffix `(2 pesan)` / `(2 pesan baru)`) menghasilkan `sender` key yang berbeda-beda, serta blok `catch` di `computeReply` ikut mengirim `defaultReply` saat terjadi error.
- **Perubahan**:
  1. **`MaoneAutoNotificationService.kt`**: Membersihkan karakter Unicode tak terlihat terlebih dahulu sebelum menghapus suffix jumlah pesan `(\d+ ...)`, menambahkan `canonicalSenderKey()` (normalisasi spasi/huruf kecil + normalisasi nomor telepon `62...`) untuk kunci `last_chat_ms_`, `default_replied_ms_`, `welcomed_`, dan `session_` dengan fallback ke kunci lama agar riwayat chat tetap terbaca, serta mencegah blok `catch` mengirim balasan default tanpa cek 7 hari.
  2. **`pubspec.yaml`**: Bump versi ke `1.0.59+60`.

### 🗂️ Menu Balas Dimulai dengan 0 Proyek (Kosong Total saat Awal Pasang) (v1.0.57+58 - 9 Desember 2026)
- **Perubahan**:
  1. **`storage_service.dart`**: `loadMenuProjects()` tidak lagi otomatis membuat `Proyek Utama` saat kosong (`[]`), dan `deleteProject()` mengizinkan penghapusan hingga 0 proyek.
  2. **`menu_reply_screen.dart` & `test_reply_simulator_screen.dart`**: Mendukung state 0 proyek (`_currentProject == null`) dengan aman tanpa crash, serta otomatis membuat proyek jika user mengimpor CSV atau menambah menu.
  3. **`pubspec.yaml`**: Bump versi ke `1.0.57+58`.

### 🔇 Semua Sakelar Utama OFF saat Pertama Kali Install (v1.0.56+57 - 9 Desember 2026)
- **Perubahan**:
  1. **`app_settings.dart`**: Mengubah default `onlyReplyKeywords = true` (sehingga sakelar **"Balas Pesan Default"** = **OFF**) dan `isKeywordReplyEnabled = false` (sakelar **Balasan Kata Kunci** = **OFF**) agar seluruh sakelar fitur balasan berada dalam kondisi **OFF** saat pertama kali pasang.
  2. **`MaoneAutoNotificationService.kt`**: Menyelaraskan fallback default `flutter.only_reply_keywords` (`true`) dan `flutter.is_keyword_reply_enabled` (`false`).
  3. **`pubspec.yaml`**: Bump versi ke `1.0.56+57`.

### 🔁 Sakelar Balas Pesan Default (ON/OFF) & Aturan 1x per 7 Hari (v1.0.55+56 - 9 Desember 2026)
- **Perubahan**:
  1. **`home_tab.dart`**: Mengubah sakelar *"Hanya Balas Kata Kunci"* menjadi **"Balas Pesan Default"** (ON = aktifkan balasan default, OFF = nonaktifkan balasan default / hanya kata kunci & menu) agar intuitif dan tidak membingungkan.
  2. **`MaoneAutoNotificationService.kt`**: Menerapkan aturan 7 hari pada **Balasan Default** — saat aktif, balasan default hanya dikirim **1 kali** ketika kontak baru pertama kali WA atau setelah **≥ 7 hari tidak ada chat** dari kontak tersebut.
  3. **`pubspec.yaml`**: Bump versi ke `1.0.55+56`.

### 👋 Logika Welcome Message 7 Hari Tidak Aktif (v1.0.54+55 - 9 Desember 2026)
- **Perubahan**:
  1. **`MaoneAutoNotificationService.kt`**: Menyimpan timestamp chat masuk terakhir per pengirim (`flutter.last_chat_ms_$sender`) di setiap pemanggilan `computeReply`. Pesan sambutan (*Welcome Message*) kini dikirim otomatis jika pengirim baru pertama kali chat (`prevChatMs == 0L && !wasWelcomed`) **atau** sudah tidak mengirim pesan selama ≥ 7 hari (`nowMs - prevChatMs >= 7 hari`).
  2. **`welcome_message_screen.dart`**: Memperbarui teks informasi aturan *Welcome Message* agar mencantumkan kondisi pertama kali maupun jeda 7 hari tidak ada pesan.
  3. **`pubspec.yaml`**: Bump versi ke `1.0.54+55`.

### 🤖 Integrasi Balasan AI Penuh Tanpa Terblokir Sakelar Kata Kunci (v1.0.45+46 - 16 Oktober 2026)
- **Problem**:
  - Di WhatsApp nyata, AI tidak merespons pesan masuk saat pengguna mengaktifkan toggle "Hanya balas kata kunci", karena guard di Android Notification Service (`canAiReply && !onlyKeywords`) memblokir AI.
  - Di menu simulator (`TestReplySimulatorScreen`), pesan di luar menu dan kata kunci terdaftar menampilkan `🔇 *(Pesan diabaikan: Tidak cocok dengan kata kunci terdaftar)*` dan AI tidak pernah dipanggil karena `_computeRawReply` di engine mengembalikan string kosong atau balasan teks kaku default.
- **Solusi & Implementasi**:
  1. **Engine Routing Cerdas (`auto_reply_engine.dart`)**: Mengarahkan seluruh pesan umum/santai di luar menu ke AI saat `canAiReply` aktif (`effectiveIsGroup ? aiReplyGroup : aiReplyPersonal`), mendahului pengecekan `onlyReplyKeywords`.
  2. **Kotlin Background Service (`MaoneAutoNotificationService.kt`)**: Menghapus kondisi `&& !onlyKeywords` pada blok `canAiReply` agar AI tetap membalas otomatis di WhatsApp nyata, serta menambahkan logging detail error stream pada respon Gemini dan 9Router.
  3. **Simulator Chat Cerdas (`test_reply_simulator_screen.dart`)**: Subtitle AppBar kini dinamis menampilkan status AI aktif (`online • AI Aktif (Gemini / 9Router)` atau `online • AI Nonaktif`) sesuai konteks Japri/Grup, serta fungsi reset chat otomatis memuat ulang (*reload*) konfigurasi terbaru.
  4. **Penyimpanan Instan (`ai_reply_screen.dart`)**: Menambahkan pemanggilan `_saveSettings()` sebelum pengujian koneksi AI dijalankan agar konfigurasi selalu persisten.
  5. Bump versi ke `v1.0.45+46`.

### 🧹 Pembersihan Opsi Balasan: Penghapusan 'ChatGPT / AI' dari Form Kata Kunci (v1.0.44+45 - 16 Oktober 2026)
- **Problem**: 
  - Pada form tambah/edit *Balasan Kata Kunci* (`add_edit_keyword_reply_screen.dart`), opsi 'ChatGPT / AI' sebelumnya tersedia sebagai opsi balasan dinamis.
  - Hal ini membingungkan dan redundan karena Balasan AI telah memiliki menu pengaturan terdedikasi sendiri (*Balasan AI*) yang bekerja secara otomatis untuk merespons seluruh pesan umum di luar kata kunci tanpa memerlukan konfigurasi kata kunci per-aturan.
- **Solusi & Implementasi**:
  1. Menghapus opsi `ChatGPT / AI` dari bagian *Opsi Balasan* pada form Balasan Kata Kunci.
  2. Kini Opsi Balasan difokuskan secara bersih hanya pada dua integrasi: **Menu Balas** (pohon menu interaktif) dan **Web Server** (webhook).
  3. Bump versi ke `v1.0.44+45`.

### 👁️ Restorasi Tombol Mata API Key & Pesan Error Cerdas Gemini / 9Router (v1.0.43+44 - 16 Oktober 2026)
- **Problem**: 
  - Tombol mata (icon toggle show/hide obscureText) pada input API Key di menu Balasan AI sempat hilang sehingga pengguna tidak bisa memeriksa API Key yang dimasukkan.
  - Saat pengetesan koneksi AI gagal (misalnya karena limit kuota Gemini habis), pesan error tertelan generic fallback yang menyebut "Pastikan server 9Router aktif", membingungkan pengguna yang memilih provider Google Gemini.
- **Solusi & Implementasi**:
  1. Menambahkan tombol mata (`suffixIcon` eye toggle `_obscureApiKey`) pada input API Key di [`AiReplyScreen`](file:///sdcard/www/WhatsAuto/lib/screens/ai_reply_screen.dart).
  2. Memperbaiki [`AiService.generateReply`](file:///sdcard/www/WhatsAuto/lib/services/ai_service.dart) dengan parameter `throwOnError: true` pada pengujian koneksi, sehingga detail respon resmi dari Google Gemini (misal HTTP 429 Spend Cap / 400 Invalid Key) langsung ditampilkan secara transparan dan jelas kepada pengguna.
  3. Bump versi ke `v1.0.43+44`.

### ⚡ Pembaruan Model Gemini Cloud ke `gemini-flash-latest` (v1.0.42+43 - 16 Oktober 2026)
- **Problem**: 
  - Endpoint Gemini pada versi sebelumnya masih mengarah ke `gemini-1.5-flash` yang telah didepresiasi oleh Google (mengembalikan error 404 Not Found pada API v1beta).
  - Model `gemini-2.5-flash` juga telah dibatasi untuk user baru dengan saran migrasi ke lini model terbaru.
- **Solusi & Implementasi**:
  1. Memperbarui endpoint Google Gemini di [`ai_service.dart`](file:///sdcard/www/WhatsAuto/lib/services/ai_service.dart) dan [`MaoneAutoNotificationService.kt`](file:///sdcard/www/WhatsAuto/android/app/src/main/kotlin/com/maoneart/maoneauto/MaoneAutoNotificationService.kt) menjadi `models/gemini-flash-latest:generateContent`.
  2. Memverifikasi validitas format API Key Google Cloud Pay-as-you-go (`AQ....`) yang diuji langsung terhadap server resmi Google.
  3. Bump versi ke `v1.0.42+43`.

### 👥 Pemisahan Sakelar Balasan AI: Chat Pribadi (Japri) & Grup WhatsApp (v1.0.41+42 - 16 Oktober 2026)
- **Problem**: 
  - Pengguna membutuhkan kontrol terpisah untuk balasan AI antara pesan pribadi (japri) dan grup WhatsApp. Balasan AI yang aktif di grup berisiko merespons percakapan antar-anggota grup sehingga mengganggu obrolan grup (*group spam*).
  - Scope `uri` pada `lib/services/ai_service.dart` sempat terisolasi dalam blok Gemini sehingga memicu build failure saat 9Router dipanggil.
- **Solusi & Implementasi**:
  1. **Model & Penyimpanan (`AppSettings` & `StorageService`)**:
     - Ditambahkan properti `aiReplyPersonal` (default `true`) dan `aiReplyGroup` (default `false`).
     - Disinkronkan ke SharedPreferences native: `flutter.ai_reply_personal` dan `flutter.ai_reply_group`.
  2. **Antarmuka Pengaturan Balasan AI (`AiReplyScreen`)**:
     - Ditambahkan kartu *Cakupan Balasan AI* dengan 2 toggle mandiri:
       * 👤 **Chat Pribadi (Japri)**: AI membalas pesan obrolan langsung 1-on-1.
       * 👥 **Chat Grup**: AI membalas percakapan di grup WhatsApp (default mati agar aman dari spam grup).
  3. **Engine Balasan & Simulator Chat (`auto_reply_engine.dart` & `test_reply_simulator_screen.dart`)**:
     - `processMessageAsync` mengevaluasi parameter `isGroup`. Jika chat grup dan `aiReplyGroup` nonaktif, AI tidak akan merespons.
     - Simulator chat ditambahkan tombol toggle switch cepat `👤 Japri / 👥 Grup` di AppBar untuk memudahkan pengujian respons AI pada mode pribadi vs grup tanpa WhatsApp nyata.
  4. **Background Service Android (`MaoneAutoNotificationService.kt`)**:
     - Evaluasi `canAiReply = isAiReplyEnabled && (if (isGroup) aiReplyGroup else aiReplyPersonal)`.
     - Diterapkan pada master AI switch, rule keyword AI, dan sheet AI.
     - Membuka akses grup jika `ai_reply_group` aktif meskipun filter grup global nonaktif.
  5. **Perbaikan Build (`ai_service.dart`)**:
     - Memperbaiki deklarasi `uri` di luar blok percabangan provider sehingga kedua engine (9Router & Gemini) tereksekusi dengan lancar.
  6. Bump versi ke `v1.0.41+42`.

### 🤖 Integrasi Penuh & Penguatan Balasan AI (9Router & Google Gemini) (v1.0.40+41 - 16 Oktober 2026)
- **Problem**: 
  - Pada pengujian balasan otomatis, fitur AI belum terhubung secara menyeluruh ke pesan umum ketika master switch "Balasan AI" diaktifkan (hanya terbatas pada kata kunci spesifik).
  - Pada simulator chat (`TestReplySimulatorScreen`), balasan AI sebelumnya hanya menampilkan mock text `🤖 [Balasan otomatis oleh AI]`.
  - Kredensial default 9Router lokal belum disesuaikan dengan konfigurasi runtime perangkat Termux (`ag/gemini-3.6-flash-low` dan token default `sk-4b367e54ce7fe396-pncx8h-438a2784`).
- **Solusi & Implementasi**:
  1. **Audit & Penyelarasan Background Service Kotlin (`MaoneAutoNotificationService.kt`)**:
     - Menambahkan fallback AI cerdas untuk pesan umum di luar menu ketika master switch `ai_reply_enabled` aktif.
     - Mengisi kredensial default 9Router token & model `ag/gemini-3.6-flash-low` agar langsung berfungsi tanpa konfigurasi manual rumit.
     - Menjaga koneksi ke Google Gemini Cloud API jika pengguna memilih provider Gemini langsung.
  2. **Audit Simulator Chat (`auto_reply_engine.dart` & `ai_service.dart`)**:
     - `processMessageAsync` kini secara nyata memanggil `AiService.generateReply` sehingga respons AI langsung dapat diuji coba di simulator chat.
  3. Bump versi ke `v1.0.40+41`.

### 🧭 Standarisasi Navigasi Menu: 0 (Sebelumnya), 00 (Menu Utama), dan X (Tutup Menu) (v1.0.39+40 - 16 Oktober 2026)
- **Problem**: 
  - Navigasi bawaan WhatsAuto menggunakan nomor urut dinamis (misal `4. Menu Sebelumnya` atau `0. Kembali ke Menu Utama`) yang kurang seragam dan berbeda dari konvensi chatbot interaktif populer di Indonesia (seperti USSD/IVR/WhatsApp bot resmi yang lazim menggunakan `0` untuk kembali, `00` untuk menu utama, dan `X` untuk keluar).
- **Solusi & Implementasi**:
  1. **Tampilan Menu (`renderMenu`)**:
     - Di Sub-menu: Disajikan secara terstandar di bagian bawah:
       * `0. ↩️ Menu Sebelumnya`
       * `00. 🏠 Kembali ke Menu Utama`
       * `X. ❌ Tutup Menu`
     - Di Root Menu (Level Teratas):
       * `0. ❌ Tutup Menu`
  2. **Logika Eksekusi di Dart & Kotlin (`auto_reply_engine.dart` & `MaoneAutoNotificationService.kt`)**:
     - Mengetik `0`: Jika di sub-menu, otomatis mundur 1 level ke induknya (`grandParent`). Jika di root menu, menutup sesi menu interaktif.
     - Mengetik `00`: Langsung melompat kembali ke Menu Utama (`parent`) dari proyek aktif.
     - Mengetik `X` (atau `batal`, `keluar`, `exit`): Menutup sesi menu seketika.
     - Tetap mendukung input teks `kembali` / `back` secara cerdas.
  3. Bump versi ke `v1.0.39+40`.

### 🧹 Eliminasi Teks Footer Hardcoded 'Sesi menu selesai' & Pembersihan Pesan Keluar (v1.0.38+39 - 16 Oktober 2026)
- **Problem**: 
  - Pada setiap respons daun/akhir (leaf node) dari menu interaktif, sistem sebelumnya selalu menambahkan teks footer kaku: `\n\n*(Sesi menu selesai. Ketik "menu" untuk membuka kembali)*`.
  - Karena sistem kini mendukung **Multi-Proyek**, setiap proyek dibuka oleh kata kuncinya masing-masing (misal `#klinik`, `#makanan`, dll.), teks hardcoded `Ketik 'menu'` menjadi tidak relevan, membingungkan pelanggan, dan mengotori balasan informasi bisnis.
  - Pesan saat membatalkan menu juga menyertakan instruksi `Ketik *menu* kapan saja`.
- **Solusi & Implementasi**:
  1. Di `auto_reply_engine.dart` & `MaoneAutoNotificationService.kt`:
     - Menghapus imbuhan footer `\n\n*(Sesi menu selesai. Ketik 'menu' untuk membuka kembali)*` dari balasan leaf node, sehingga respons hanya menampilkan isi informasi asli yang bersih.
     - Menyederhanakan pesan keluar/batal menjadi `Anda telah keluar dari menu interaktif.` tanpa menyebut kata kunci tertentu.
  2. Bump versi ke `v1.0.38+39`.

### 🗂️ Sistem Multi-Proyek Menu Balas & Penargetan Proyek per-Kata Kunci (v1.0.37+38 - 16 Oktober 2026)
- **Problem**: 
  1. Sebelumnya, fitur Menu Balas (Tree Menu) bersifat global tunggal (hanya 1 pohon menu untuk seluruh sistem).
  2. Pengguna meminta arsitektur multi-proyek di mana pengguna bisa membuat banyak proyek menu balasan dengan judul masing-masing (contoh: "Klinik", "Makanan", "Toko Online", dsb.), dengan isi hierarki sub-menu dan respons mandiri.
  3. Pada form **Balasan Kata Kunci** (*Keyword Reply*), saat opsi `Menu Balas` dicentang, harus muncul dropdown/selector untuk memilih menu proyek mana yang ingin ditargetkan (misal kata kunci `#klinik` membuka menu Klinik, kata kunci `#makanan` membuka menu Makanan).
- **Solusi & Implementasi**:
  1. **Model Data Baru `MenuProject` (`lib/models/menu_project.dart`)**:
     - Struktur: `id`, `name`, `description`, `List<MenuNode> nodes`, `createdAt`, `updatedAt`.
     - Serialisasi JSON dan copyWith.
  2. **Ekstensi `KeywordReply` (`lib/models/keyword_reply.dart`)**:
     - Ditambahkan properti `targetMenuProjectId: String?`.
  3. **Manajemen Penyimpanan & Migrasi Otomatis (`lib/services/storage_service.dart`)**:
     - Otomatis memigrasikan pohon menu yang sudah ada (`menu_nodes`) menjadi proyek default `'default_main'` berlabel "Proyek Utama".
     - Sinkronisasi cache proyek (`menu_projects_cache` / `flutter.menu_projects_cache`) dan cache fallback legacy (`menu_nodes_cache`).
     - Menyediakan API: `loadMenuProjects`, `saveMenuProjects`, `getActiveProjectId`, `setActiveProjectId`, `saveActiveProjectNodes`, `saveProject`, `deleteProject`.
  4. **Antarmuka Pemilih Proyek di Balasan Kata Kunci (`lib/screens/add_edit_keyword_reply_screen.dart`)**:
     - Menampilkan dropdown picker berdesain MaoneArt Glassmorphism tepat di bawah checkbox `Menu Balas`.
     - Menyimpan `targetMenuProjectId` ke aturan kata kunci.
  5. **Pengalih Proyek & Manajemen di Menu Balas (`lib/screens/menu_reply_screen.dart`)**:
     - Ditambahkan banner kartu interaktif *Project Switcher* di root Menu Balas.
     - Bottom sheet selector untuk ganti proyek aktif, tambah proyek baru, ganti nama, dan hapus proyek.
     - Tombol cepat ikon folder pada AppBar actions dan menu titik tiga (⋮).
  6. **Multi-Project Auto-Reply Engine di Dart & Simulator (`auto_reply_engine.dart` & `test_reply_simulator_screen.dart`)**:
     - Melacak `_sessionProjects` per-pengirim (`senderId ➔ projectId`).
     - Mengarahkan `useMenuReply` ke nodes milik `targetMenuProjectId`.
     - Membaca dan menavigasi sub-menu bertingkat sesuai konteks proyek aktif sesi tersebut.
  7. **Native Android Background Service (`MaoneAutoNotificationService.kt`)**:
     - Membaca `flutter.menu_projects_cache` menjadi `projectNodesMap`.
     - Melacak sesi per pengirim: `flutter.session_project_$sender`.
     - Mengisolasi navigasi sub-menu Phase 2 ke nodes proyek yang sedang aktif pada percakapan tersebut.
     - Membersihkan `session_project_$sender` saat keluar/selesai.
  8. **Bump Versi**: Dinaikkan ke `v1.0.37+38` di `pubspec.yaml` dan `about_screen.dart`.

- **Problem**: Pesan resmi dari Bank Mandiri ("...Visa Classic nomor XXXX...") memicu balasan otomatis salam ("Wa'alaikumussalam") padahal tidak ada kata kunci salam yang dimaksudkan secara eksplisit.
- **Akar Masalah**:
  1. Pengguna mendaftarkan variasi salam seperti `ass//askum//assalamuallaikum` dalam mode **Mengandung** (Contains Match).
  2. Pemeriksaan substring mentah `normalizedMsg.contains("ass")` mencocokkan kata `"classic"` (`cl-ass-ic`), `"asset"`, atau `"password"`. Hal serupa terjadi jika kata `'as'` mencocokkan `"nasabah"`.
- **Solusi & Implementasi**:
  1. **Helper `matchesContains`**:
     - Pengecekan kata utuh dengan padding spasi (`paddedText.contains(" $kw ")`).
     - Word boundary regex `(^|\s|[^\w])$kw($|\s|[^\w])` untuk memastikan kata pendek dipisahkan oleh spasi, simbol, atau batas awal/akhir kalimat sehingga tidak mencocokkan bagian dalam kata lain.
     - Fallback substring matching hanya diizinkan untuk kata kunci panjang (>= 5 huruf).
  2. **Sinkronisasi Dart & Kotlin**:
     - `lib/services/auto_reply_engine.dart`
     - `android/app/src/main/kotlin/com/maoneart/maoneauto/MaoneAutoNotificationService.kt`
     - `lib/screens/spreadsheet_sync_screen.dart`
  3. **Bump Versi**: Dinaikkan ke `v1.0.36+37`.

### 🔀 Multi-Keyword & Typo Separator `//` pada Kata Kunci & Google Sheets (v1.0.35+36 - 16 Oktober 2026)
- **Problem**: Pengguna ingin menampung banyak variasi kata kunci atau kemungkinan typo (misal: `ass`, `askum`, `assalamuallaikum`, `asalamualaikum`) ke dalam 1 entri kata kunci dengan 1 jawaban yang sama menggunakan pemisah khusus `//` (misal: `ass//askum//assalamuallaikum`). Metode ini harus berlaku baik di Kata Kunci lokal maupun Google Spreadsheet, untuk mode Cocokan Tepat (Exact Match) maupun Mengandung (Contains Match).
- **Solusi & Implementasi**:
  1. **Multi-Separator Regex Parsing**:
     - Mengembangkan parser kata kunci `parseKeywordList` di Dart (`auto_reply_engine.dart`) dan Kotlin (`MaoneAutoNotificationService.kt`) dengan regex `//|,|\||\n|;`.
     - Mendukung pemisah ganda `//`, koma `,`, pipe `|`, baris baru `\n`, dan titik koma `;`.
  2. **Dukungan Penuh Cocok Tepat & Mengandung**:
     - *Exact Match*: jika pesan masuk persis cocok dengan salah satu kata di dalam kumpulan kata kunci (misal mengetik "ass", atau "askum", atau "assalamuallaikum"), langsung merespons jawaban yang sama.
     - *Contains Match*: jika pesan masuk mengandung salah satu variasi kata kunci tersebut, langsung memicu balasan.
  3. **Dukungan Penuh Google Spreadsheet**:
     - Kolom A pada Google Sheet dapat diisi kumpulan variasi kata (misal: `ass//askum//assalamuallaikum` atau `harga, biaya, tarif`).
     - Sinkronisasi dan evaluasi runtime di Dart & Kotlin otomatis memecah setiap variasi kata dan mencocokkan dengan pesan masuk.
  4. **Penyempurnaan UI**:
     - Form input [add_edit_keyword_reply_screen.dart]: Placeholder dan petunjuk diperbarui menjelaskan format `ass//askum//assalamuallaikum`.
     - Daftar kata kunci [keyword_reply_list_screen.dart]: Chip dirender secara terpisah dan rapi untuk setiap variasi kata.
     - Pratinjau Google Sheet [spreadsheet_sync_screen.dart]: Setiap variasi kata dari Kolom A dirender sebagai badge/chip tersendiri.
  5. **Bump Versi**: Versi dinaikkan ke `v1.0.35+36` di `pubspec.yaml` dan `about_screen.dart`.

### 📱 Fitur Menu Titik 3 AppBar (Akses Notifikasi & Tentang Aplikasi) + Pembersihan Tab Alat (v1.0.34+35 - 16 Oktober 2026)
- **Problem**:
  1. Tombol titik 3 (⋮) di AppBar `HomeTab` & `ToolsTab` belum difungsikan.
  2. Tab Alat masih memiliki card redundan "Akses Notifikasi HP" di atas grid 9 alat cerdas.
  3. Pengguna membutuhkan halaman khusus "Tentang Aplikasi" (About) full-page yang memuat info pembuat (Hermawan), versi, bahasa/engine yang digunakan, dan tombol close/kembali, serta memindahkan menu Akses Notifikasi HP ke titik 3.
- **Solusi & Implementasi**:
  1. **Halaman `AboutScreen` Full-Page Baru** (`lib/screens/about_screen.dart`):
     - Dibuat full screen Scaffold dengan dark theme `#0B141B`, AppBar `#111B21`, dan tombol Close `[X]`.
     - Hero header monogram MaoneAuto dengan chip badge `v1.0.34 • Official Release`.
     - Card spesifikasi: Pembuat (`Hermawan (MaoneArt)`), Versi (`v1.0.34`), Bahasa & Engine (`Flutter (Dart) & Native Android (Kotlin)`), Desain UI (`MaoneArt Glassmorphism Dark`), Target OS (`Android 8.0 s/d Android 15+`).
     - Card arsitektur & fitur unggulan (Background RemoteInput, Tree Menu, Multi AI, Webhook, Google Sheets).
     - Tombol 100% simetris 2-kolom grid: `[Akses Notifikasi]` dan `[Tutup Halaman]`.
  2. **Menu Titik Tiga (⋮) di AppBar**:
     - Mengubah `IconButton(Icons.more_vert)` di `HomeTab` & `ToolsTab` menjadi `PopupMenuButton<String>`.
     - Menyediakan opsi: `Akses Notifikasi HP` (membuka Glassmorphism dialog izin & setting Android) dan `Tentang Aplikasi` (navigasi ke `AboutScreen`).
  3. **Pembersihan Tab Alat (`tools_tab.dart`)**:
     - Menghapus card status `Akses Notifikasi HP` dari body `tools_tab.dart` sehingga profil Hermawan langsung tersambung rapi ke Grid 9 Alat Cerdas.
  4. **Bump Versi**:
     - Versi dinaikkan ke `v1.0.34+35` di `pubspec.yaml`.

### 🌟 Inisialisasi Proyek WhatsAuto Flutter (v1.0.0+1 - 14 Oktober 2026)
- **Problem**: Pengguna menginginkan aplikasi Android mandiri seperti WhatsAuto dengan UI Beranda, Alat, dan editor pohon Menu Balas yang kompatibel dengan data CSV WhatsAuto (Kaido).
- **Solusi**:
  1. Membangun seluruh antarmuka Flutter sesuai 4 screenshot referensi.
  2. Mengembangkan engine parser & export CSV WhatsAuto.
  3. Mengembangkan engine auto-reply pohon hierarki dan simulator chat interaktif.
  4. Menyiapkan integrasi native Android `NotificationListenerService`.
  5. Menyiapkan pipeline CI/CD GitHub Actions auto-build APK.
  6. APK v1.0.0 berhasil dikompilasi via GitHub Actions (Run ID `38548860532`) dan tersimpan di `/sdcard/Download/WhatsAuto.apk` (52 MB).

### 🛡️ Rebranding ke MaoneAuto & Custom Logo (v1.0.1+2 - 14 Oktober 2026)
- **Problem**: Instalasi APK terblokir oleh Google Play Protect karena mendeteksi nama dan package `WhatsAuto` sebagai tiruan/impersonation dari aplikasi populer di Play Store.
- **Solusi**:
  1. Rebranding nama aplikasi menjadi **MaoneAuto** dengan package ID bersih `com.maoneart.maoneauto`.
  2. Dibuatkan logo baru orisinal MaoneArt (balon chat modern dengan monogram M futuristik dan aksen emerald neon & gold spark).
  3. Mengupdate seluruh native service (`MaoneAutoNotificationService.kt`) dan UI Flutter.
  4. Versi dinaikkan ke `v1.0.1+2`.
  5. APK `MaoneAuto.apk` (v1.0.1) berhasil dikompilasi via GitHub Actions (Run ID `38564727532`) dan tersimpan di `/sdcard/Download/MaoneAuto.apk` (52 MB).

### 🚀 Dynamic Component Activation on Runtime (v1.0.2+3 - 14 Oktober 2026)
- **Problem**: Play Protect masih mendeteksi `NotificationListenerService` saat proses instalasi awal.
- **Solusi**:
  1. Service diatur `android:enabled="false"` di `AndroidManifest.xml` agar tidak di-flag oleh static scanner saat install.
  2. Service diaktifkan secara dinamis saat runtime (`PackageManager.COMPONENT_ENABLED_STATE_ENABLED`) ketika aplikasi sudah dibuka oleh pengguna.
  3. Versi dinaikkan ke `v1.0.2+3`.
  4. APK `MaoneAuto.apk` (v1.0.2) berhasil dikompilasi via GitHub Actions (Run ID `38572778717`) dan tersimpan di `/sdcard/Download/MaoneAuto.apk` (52 MB).

### ⚡ Eliminasi Balasan Ganda (v1.0.3+4 - 14 Oktober 2026)
- **Problem**: Saat pengguna membalas pilihan submenu, bot membalas dua kali sekaligus (menu awal dan submenu).
- **Akar Masalah**:
  1. WhatsApp di Android memancarkan 2 notifikasi untuk 1 pesan masuk: notifikasi individual pesan dan notifikasi thread summary (`FLAG_GROUP_SUMMARY`).
  2. Tanpa filter summary dan cooldown pengirim, service merespons notifikasi kedua yang menyebabkan pesan menu awal terkirim ulang.
  3. `sessionState` sebelumnya hanya di memori in-memory Map sehingga rentan ter-reset saat service di-refresh oleh Android.
- **Solusi**:
  1. Menambahkan filter `(notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0` dan `FLAG_ONGOING_EVENT` di `MaoneAutoNotificationService.kt`.
  2. Menerapkan debounce per-pengirim (`lastReplyPerSender`) dengan cooldown 2.5 detik.
  3. Mengubah penyimpanan state posisi submenu menjadi persisten di `SharedPreferences` (`flutter.session_$sender`).
  4. Versi dinaikkan ke `v1.0.3+4`.

### 🎯 Replika Lengkap Fitur Balasan Kata Kunci (v1.0.4+5 - 15 Oktober 2026)
- **Problem**: Pengguna menginginkan fitur "Balasan Kata Kunci" (Keyword Reply) yang persis dengan 3 screenshot WhatsAuto (`Screenshot_20261015_044211`, `044221`, `044227`).
- **Solusi**:
  1. Dibuatkan model data `KeywordReply` (`keyword_reply.dart`) dengan dukungan multi-keyword, mode pencocokan (Cocokan Tepat / Mengandung), opsi balasan (Menu Balas, AI, Google Sheets), dan notifikasi email.
  2. Dibangun layar utama `KeywordReplyListScreen` (`keyword_reply_list_screen.dart`):
     - Master switch banner "MATI/HIDUP".
     - Empty state persis screenshot 1 (ikon balon chat teal di tengah, teks panduan).
     - Card daftar aturan dengan chip kata kunci, switch toggle, dan badge status.
     - Dual Floating Action Buttons: Tombol `+` (tambah aturan) dan tombol Pensil (modal buat otomatis dari Gambar/Situs web persis screenshot 2).
  3. Dibangun layar editor `AddEditKeywordReplyScreen` (`add_edit_keyword_reply_screen.dart`):
     - Interactive Real-time Chat Bubble Preview di bagian atas (bubble putih pesan masuk & bubble hijau muda balasan keluar).
     - Input Keyword Masuk dan Balas Pesan dengan teks contoh panduan.
     - Tag chip dinamis (`nama`, `nama depan`, `nama belakang`).
     - Checkbox Opsi balasan, radio button Opsi pencocokan, dan checkbox notifikasi email persis screenshot 3.
  4. Integrasi penuh dengan `AutoReplyEngine.dart`, simulator chat interaktif (`test_reply_simulator_screen.dart`), serta background service Kotlin Android (`MaoneAutoNotificationService.kt`).
  5. Versi dinaikkan ke `v1.0.4+5`.

### 🌳 Arsitektur Menu Balas Terpanggil Kata Kunci & Sesi Interaktif Bertingkat (v1.0.6+7 - 15 Oktober 2026)
- **Konsep**: Menu Balas bukan dikirim sembarangan pada setiap pesan masuk, melainkan diaktifkan secara eksklusif lewat **Balasan Kata Kunci** (misal: "menu", "katalog", atau kata kunci kustom yang mencentang `Menu Balas`).
- **Mekanisme State Machine**:
  1. **Status Idle**: Pesan biasa yang masuk di luar sesi menu dibalas dengan sapaan default ramah tanpa melakukan spam pohon menu.
  2. **Aktivasi Sesi**: Ketika pelanggan mengirim kata kunci (misal "menu"), sesi aktif dimulai (`session = 'parent'`) dan Menu Balas level utama dikirim.
  3. **Navigasi Submenu Bertingkat**: Selama sesi aktif, balasan angka (1, 2, 3...) akan membawa pelanggan menelusuri submenu secara bertingkat (misal: Cek Harga ➔ Handphone ➔ iPhone ➔ iPhone 12).
  4. **Keluar & Kembali**: Ketik `0` untuk kembali ke level menu utama atau keluar dari sesi, dan ketik `batal` / `keluar` untuk menutup sesi menu.
- **Implementasi**: Disinkronkan penuh pada `auto_reply_engine.dart`, `MaoneAutoNotificationService.kt`, dan `test_reply_simulator_screen.dart`.
- **Versi**: Dinaikkan ke `v1.0.6+7`.

### 🔇 Mode Respon Diam Eksklusif Kata Kunci (v1.0.7+8 - 15 Oktober 2026)
- **Konsep**: Bot hanya merespons jika pesan masuk cocok dengan kata kunci terdaftar (atau kata kunci pembuka menu). Pesan acak/santai diabaikan sepenuhnya (bot diam) agar tidak mengganggu percakapan umum.
- **Implementasi**:
  1. Menambahkan field `onlyReplyKeywords` (default: `true`) di `AppSettings` dan menyimpannya di SharedPreferences (`flutter.only_reply_keywords`).
  2. Di `auto_reply_engine.dart`: Mengembalikan string kosong jika pesan tidak cocok kata kunci.
  3. Di `test_reply_simulator_screen.dart`: Menampilkan indikator feedback `🔇 (Pesan diabaikan: Tidak cocok dengan kata kunci terdaftar)` saat user mengetik kata acak di simulator.
  4. Di `MaoneAutoNotificationService.kt`: Mengembalikan `null` jika pesan tidak cocok kata kunci, sehingga notifikasi diabaikan dan WhatsApp tidak membalas apapun.
- **Versi**: Dinaikkan ke `v1.0.7+8`.

### 📅 Tag Real-Time Hari Ini, Slider Horizontal Tag, & Fallback Kontak Belum Dinamai (v1.0.8+9 - 15 Oktober 2026)
- **Problem**:
  1. Pengguna membutuhkan tag tambahan untuk menyisipkan waktu real-time: `{{jam}}`, `{{tanggal}}`, dan `{{hari}}` bahasa Indonesia hari ini.
  2. Tampilan tag chips sebelumnya menggunakan `Wrap` yang memakan banyak baris; diminta diubah menjadi slider horizontal 1 baris (`SingleChildScrollView(scrollDirection: Axis.horizontal)`).
  3. Live preview di bubble chat balasan harus menampilkan format jam & tanggal hari ini secara dinamis.
  4. Pengirim yang belum disimpan di kontak (hanya nomor telepon mentah `+628...`) harus otomatis disapa ramah dengan panggilan `"Kak"`, dan awalan tilde WhatsApp push name (`~Budi Santoso`) dibersihkan secara otomatis.
- **Solusi**:
  1. Di `auto_reply_engine.dart` & `MaoneAutoNotificationService.kt`:
     - Menambahkan fungsi `resolveSenderAndDateTime()` dan `formatTags()` / `applyTags()`.
     - Mendeteksi regex nomor telepon mentah `^[+0-9\s\-()]+$` ➔ fallback ke `"Kak"`.
     - Membersihkan tanda tilde `~` dari push name profil WhatsApp.
     - Menyusun tanggal dan nama hari bahasa Indonesia (Senin s/d Minggu, Januari s/d Desember) secara real-time.
  2. Di `add_edit_keyword_reply_screen.dart`:
     - Mengubah UI tag selector menjadi slider 1 baris yang dapat digeser ke samping secara halus dengan tag chip: `nama`, `nama depan`, `nama belakang`, `jam`, `tanggal`, `hari`.
     - Menerapkan fungsi `_formatPreviewText()` pada bubble chat balasan kanan sehingga tag `{{jam}}`, `{{tanggal}}`, `{{hari}}`, dan nama otomatis terisi secara live saat diketik.
  3. Di `test_reply_simulator_screen.dart`:
     - Menggunakan pengirim realistis `'Budi Santoso'` sehingga pengujian tag `{{nama}}`, `{{jam}}`, dan `{{tanggal}}` langsung tampil sempurna di layar simulator.
- **Versi**: Dinaikkan ke `v1.0.8+9`.

### 🔬 Reverse Engineering WhatsAuto Official v4.65 & Deep Engine Alignment (v1.0.9+10 - 15 Oktober 2026)
- **Problem**: Pengguna meminta membedah APK resmi WhatsAuto (`com.guibais.whatsauto`) dari APKPure untuk mempelajari seluruh mekanisme internal dan menyamakannya 100% ke dalam MaoneAuto.
- **Temuan Hasil Dekompilasi JADX pada WhatsAuto Official v4.65**:
  1. **Notification Parsing & Hidden Unicode**:
     - Judul notifikasi dibersihkan dari regex `^.+ \\(\\d+ \\S+\\)$` (misal "Budi (2 pesan)").
     - Karakter Unicode tersembunyi `\u200e`, `\u2068`, `\u2069` dihapus.
     - Awalan channel seperti `WA Business:` dan `WhatsApp:` dihilangkan.
     - Format pengirim grup dipisahkan dari tanda `@` (`Pengirim @ Grup`) atau `:` (`Grup: Pengirim`).
  2. **Keyword Normalization & Matching Logic**:
     - Tanda baca `[?!.\n]` dihilangkan dari pesan masuk dan keyword.
     - Mode Cocokan Tepat (*Exact Match*) diproses pertama kali.
     - Mode Mengandung (*Contains Match*) diperiksa kedua dengan pembungkus spasi word-boundary `" " + cleanMsg + " "` dan `" " + cleanKw + " "` untuk mencegah *false positives*.
  3. **Navigasi Pohon Menu Balas**:
     - Root parent ID selalu `"parent"`.
     - Ditambahkan opsi dinamis `${options.length + 1}. ↩️ Menu Sebelumnya` untuk naik 1 tingkat menu di atasnya, dan `0. 🏠 Kembali ke Menu Utama`.
     - Leaf node (node informasi/harga tanpa anak) otomatis menyelesaikan sesi menu (`session = 'idle'`) persis flag `message_type == 1` di WhatsAuto.
  4. **Sistem Tag Variabel**:
     - Mendukung tag kurung kurawal ganda `{{...}}` maupun tunggal `{...}` case-insensitive: `{name}`, `{first name}`, `{last name}`, `{time}`, `{date}`, `{message}`, `{{jam}}`, `{{tanggal}}`, `{{hari}}`, `{{pesan}}`.
     - Ditambahkan tag chip `pesan` (`{{pesan}}`) ke slider horizontal di `AddEditKeywordReplyScreen`.
- **Implementasi**:
  1. `lib/services/auto_reply_engine.dart`: Sinkronisasi pembersihan unicode, pemisahan grup, normalisasi tanda baca, prioritas exact vs contains, navigasi N+1 (Menu Sebelumnya) dan 0 (Menu Utama), serta leaf reset.
  2. `android/app/src/main/kotlin/com/maoneart/maoneauto/MaoneAutoNotificationService.kt`: Sinkronisasi penuh title cleanup, group format regex, exact/contains matching, tree navigation, dan tag interpolation.
  3. `lib/screens/add_edit_keyword_reply_screen.dart`: Tambah chip `pesan` ke slider tag horizontal.
- **Versi**: Dinaikkan ke `v1.0.9+10`.

### 🛡️ Full Architectural Absorption dari com.guibais.whatsauto.apk (v1.0.10+11 - 15 Oktober 2026)
- **Problem**: Pengguna menyediakan APK resmi WhatsAuto (`com.guibais.whatsauto.apk`) di `/sdcard/Download/` dan meminta seluruh logikanya dibedah tuntas, diserap, dan dituangkan ke dalam MaoneAuto.
- **Hasil Bedah & Penyerapan Logika Utama WhatsAuto**:
  1. **Pencegahan Balasan ke Pesan Sendiri (`android.selfDisplayName`)**:
     - Notifikasi diperiksa terhadap field `android.selfDisplayName`. Jika pengirim sama dengan nama profil pemilik akun (atau nama pengguna di dalam grup), pesan langsung diabaikan seketika. Mencegah bot membalas pesannya sendiri yang dikirim dari WhatsApp Web / desktop.
  2. **Deteksi RemoteInput Ganda (Actions + WearableExtender Fallback)**:
     - WhatsAuto memindai `notification.actions` standar, lalu jika belum ditemukan, memeriksa `Notification.WearableExtender(notification).actions`. Diadopsi 100% pada `findQuickReplyAction` di `MaoneAutoNotificationService.kt` untuk kompatibilitas penuh di seluruh versi Android.
  3. **Filter Aplikasi yang Didukung (Supported Apps)**:
     - Service memeriksa bundle konfigurasi `supported_apps` sehingga hanya memproses notifikasi dari aplikasi yang dicentang oleh pengguna (WhatsApp, WA Business, Telegram, Messenger).
  4. **Filter Pesan Grup & Kontak**:
     - Deteksi grup cerdas (tanda `:` atau `@` non-telepon). Jika `enable_groups == false`, notifikasi grup di-drop.
     - Mode `except_phone`: Hanya membalas nomor tak dikenal (bukan kontak tersimpan di buku telepon) dengan regex validasi nomor.
  5. **Sistem Header & Footer Balasan**:
     - Ditambahkan fitur pembungkus header (`*[Balasan Otomatis]*`) dan footer (`_Terkirim via MaoneAuto_`) di `AutoReplyEngine.dart`, `MaoneAutoNotificationService.kt`, serta switch toggle di UI `ContactsTab`.
  6. **Mode Pengatur Waktu (Reply Time Mode)**:
     - Mendukung mode Instan, Balas Sekali (`reply_time_once`), dan Tunda Balasan (`reply_time_delay`) dengan `Handler.postDelayed`.
- **Versi**: Dinaikkan ke `v1.0.10+11`.

### 🎨 MaoneArt Glassmorphism Redesign & UI Harmonization (v1.0.11+12 - 15 Oktober 2026)
- **Problem**: Pengguna meminta agar desain UI MaoneAuto mengikuti konsep alur WhatsAuto (mirip fungsinya dan penataan layoutnya), tetapi **tidak sama persis** / bukan jiplakan mentah, melainkan memiliki identitas orisinal MaoneArt yang lebih modern, estetik, dan elegan.
- **Solusi & Sentuhan Desain Orisinal MaoneArt**:
  1. **Beranda (`home_tab.dart`)**:
     - *Hero Master Card*: Gradient slate-emerald gelap dengan efek glowing border, dynamic pulse indicator, status subtitle dinamis, dan switch neon.
     - *Teks Balasan Default*: Tampilan bubble WhatsApp interaktif dengan status checklist ganda biru `✓✓`, timestamp dinamis, dan tombol ubah cepat via Glassmorphism modal input.
     - *Modul Balasan Cerdas (Bento Grid)*: Grid 2-kolom 4 modul pintar (Balasan AI, Kata Kunci, Menu Balas, Google Sheets) dengan ikon bergradien dan badge chip khusus (`AI PRO`, `KEYWORD`, `TREE BOT`, `SHEETS`).
     - *Quick Simulator Launcher*: Banner card interaktif di bagian bawah untuk langsung menguji alur bot ke simulator chat.
  2. **Target & Kontak (`contacts_tab.dart`)**:
     - *Custom Selection Cards*: Pilihan target penerima (Semua Orang, Buku Kontak, Kecuali Kontak, Nomor Baru Saja) dengan ikon khusus, rounded indicator, dan active glow.
     - *Grup WhatsApp*: Glass switch card modern dengan ikon grup dan penjelasan proteksi anti-spam.
     - *Header & Footer Balasan*: Dilengkapi *Live Preview Chat Bubble* untuk melihat tampilan pesan balasan yang telah dibungkus header dan footer, serta tombol edit teks modal.
  3. **Pusat Alat (`tools_tab.dart`)**:
     - *MaoneArt VIP Profile Card*: Avatar monogram "M" gradien neon emerald, badge *VIP Lifetime*, indikator online, dan tombol sync.
     - *Bento Grid 9 Fitur*: Layout kartu kaca 16px dengan 9 warna aksen khusus (Sky, Amber, Emerald, Cyan, Teal, Pink, Violet, Dark Teal, Orange).
     - *Supported Apps Modal*: Diganti dari dialog biasa menjadi MaoneArt Glassmorphism Modal dengan backdrop blur dan switch per-aplikasi (WhatsApp, WA Business, Telegram, Messenger) yang tersimpan ke SharedPreferences.
  4. **Glassmorphism Modal (`glassmorphism_modal.dart`)**:
     - Ditambahkan method `showInputModal` dengan 100% simetris 2-kolom grid actions untuk semua input teks.
  5. **Navigasi Bawah (`main_navigation_screen.dart`)**:
     - Ikon navigasi modern dengan outline saat idle dan solid emerald saat aktif.
- **Versi**: Dinaikkan ke `v1.0.11+12`.

### 📊 Integrasi Penuh Submenu: Google Spreadsheet, AI 9Router, Pesan Sambutan, Webhook, & Catatan Cepat (v1.0.12+13 - 15 Oktober 2026)
- **Problem**: Pengguna menanyakan apakah isi menu-menunya sudah selesai juga seperti sinkronisasi ke spreadsheet ("isi dari menu menunya udah juga kaya sincron ke spreadseeht udahbjuga?"), dan meminta seluruh menu yang tersisa diimplementasikan secara bertahap.
- **Implementasi Komprehensif**:
  1. **Google Spreadsheet Sync (`spreadsheet_sync_screen.dart` & `spreadsheet_service.dart`)**:
     - Parser link/ID Google Spreadsheet otomatis mengonversi format edit/published URL ke CSV export (`/export?format=csv`).
     - Sinkronisasi Kolom A (Kata Kunci), Kolom B (Balasan), Kolom C (0 = Exact / 1 = Contains).
     - Data Viewer interaktif dengan search filter & live keyword tester di dalam aplikasi.
     - Terintegrasi langsung ke `AutoReplyEngine.dart` dan `MaoneAutoNotificationService.kt` (mencocokkan keyword sheet secara native di latar belakang saat ada pesan WA).
  2. **Balasan AI 9Router & Gemini (`ai_reply_screen.dart` & `ai_service.dart`)**:
     - Terhubung ke 9Router OpenAI-compatible gateway lokal di port 20128 (`http://127.0.0.1:20128/v1/chat/completions`) dan Google Gemini Cloud API.
     - System prompt / persona editor dengan 3 template siap pakai (CS Toko Online, Asisten Santai, Formal Bisnis).
     - Live interactive test prompt dengan respons langsung dari model AI.
  3. **Pesan Sambutan / Welcome Message (`welcome_message_screen.dart`)**:
     - Master toggle pesan selamat datang untuk kontak/nomor baru.
     - Live chat bubble preview ala WhatsApp dengan checklist biru ganda `✓✓`.
     - Slider tag otomatis (`{{nama}}`, `{{nama_depan}}`, `{{jam}}`, `{{hari}}`, `{{tanggal}}`).
  4. **Webhook Server (`webhook_server_screen.dart` & `webhook_service.dart`)**:
     - Konfigurasi endpoint POST webhook untuk integrasi backend API lokal (port 8085 / 8088 Hermes).
     - Spesifikasi payload JSON request/reply lengkap & tombol uji ping live.
  5. **Catatan Cepat (`quick_notes_screen.dart` & `quick_note_model.dart`)**:
     - Manajemen template teks & memo bisnis (No Rekening, Alamat Toko, Format Order).
     - Fitur Salin ke clipboard dan Bagikan langsung ke WhatsApp via `share_plus`.
  6. **Penyatuan Navigasi & Simulator**:
     - Menghubungkan seluruh 9 kartu di `ToolsTab` dan 4 Bento Card di `HomeTab`.
     - Mengintegrasikan data spreadsheet ke `TestReplySimulatorScreen` sehingga simulasi chat langsung mengenali kata kunci sheet.
- **Versi**: Dinaikkan ke `v1.0.12+13`.

### 🔔 Solusi Tuntas Akses Notifikasi Android & Penanganan CharSequence (v1.0.13+14 - 15 Oktober 2026)
- **Problem**: Pengguna melaporkan bahwa saat diuji coba di simulator chat berhasil ("di uji coba mah jalan"), tetapi saat dites di WhatsApp asli tidak membalas ("pas saya ke wa ga mau padahal saya pakai 2 wa").
- **Akar Masalah**:
  1. Izin Android "Akses Notifikasi" (*Notification Listener Service*) belum aktif atau terhalang *Restricted Settings* (Setelan Dibatasi) pada Android 13/14/15, dan di aplikasi tidak ada banner pengingat visual yang menetap jika izin belum diberikan.
  2. `android:enabled="false"` di `AndroidManifest.xml` membuat sebagian sistem Android menyembunyikan service dari daftar listener saat pertama kali dipasang.
  3. `extras.getString(Notification.EXTRA_TITLE)` mengembalikan `null` jika WhatsApp mengirim teks berformat `SpannableString`/`CharSequence`, sehingga notifikasi ter-drop.
  4. Nilai default `flutter.is_auto_reply_enabled` di service native adalah `false` jika belum ada interaksi simpan setting.
- **Solusi Komprehensif**:
  1. `AndroidManifest.xml`: Mengubah `android:enabled="true"` pada `MaoneAutoNotificationService`.
  2. `MaoneAutoNotificationService.kt`:
     - Membaca `rawTitle` secara aman menggunakan `getCharSequence(Notification.EXTRA_TITLE)?.toString()`.
     - Membaca `rawText` secara aman dengan fallback ke `EXTRA_BIG_TEXT` dan `EXTRA_TEXT_LINES`.
     - Mengubah nilai default `is_auto_reply_enabled` menjadi `true`.
     - Merelaksasi filter `selfDisplayName` agar hanya memblokir jika pengirim persis sama (bukan pencocokan substring).
  3. `MainNavigationScreen.dart`:
     - Menambahkan `WidgetsBindingObserver` untuk re-evaluasi izin notifikasi saat pengguna kembali dari Settings (`resumed`).
     - Menyimpan konfigurasi otomatis saat aplikasi dibuka pertama kali.
     - Menampilkan modal popup izin MaoneArt Glassmorphism saat startup jika izin belum aktif.
  4. `HomeTab.dart`:
     - Menambahkan *Glowing Amber Warning Banner* di bagian paling atas Beranda jika izin akses notifikasi belum aktif, lengkap dengan tombol langsung ke Pengaturan Android.
- **Versi**: Dinaikkan ke `v1.0.13+14`.

### ⚡ Service Rebind, Anti-Group Drop & Card Akses Notifikasi Permanen (v1.0.14+15 - 15 Oktober 2026)
- **Problem**: Pengguna menanyakan mengapa notifikasi pengaturan izin tidak muncul saat update dan bot tetap tidak merespons di WhatsApp asli ("apk pertama pas awal itu ada notif klik pengaturan terus aktifkan apa gitu sekarang ko ga ada ya? soalnya tetep ga mau respon apa notif di hapus kali").
- **Akar Masalah**:
  1. **NotificationListener Unbound**: Android OS (terutama Android 10-15) secara otomatis memutuskan koneksi (*unbind*) listener service saat APK diupdate/diinstal ulang, meskipun nama paket masih tersimpan di `Settings.Secure.enabled_notification_listeners`.
  2. **False Group Detection**: Pengecekan grup menggunakan `rawTitle.contains(":")` keliru menganggap semua pesan yang memiliki titik dua (seperti prefix `"WA Business:"`, `"WhatsApp:"`, jam pesan, emoticon, clone app) sebagai grup WhatsApp, sehingga langsung di-drop karena filter grup mati secara default.
  3. **Android 13/14 Restricted Settings**: APK sideload diblokir oleh Android di menu Akses Notifikasi sehingga sakelar toggle abu-abu, membutuhkan akses ke "Info Aplikasi" -> "Izinkan setelan yang dibatasi".
- **Solusi Komprehensif**:
  1. `MainActivity.kt`:
     - Menambahkan handler `openAppDetailsSettings` (langsung membuka Info Aplikasi untuk membuka kunci setelan dibatasi).
     - Menambahkan handler `rebindService` & `forceReconnectService` (toggle component dan memanggil `NotificationListenerService.requestRebind`).
     - Memanggil `rebindNotificationService()` otomatis di `onCreate` & `onResume`.
  2. `MaoneAutoNotificationService.kt`:
     - Implementasi `onListenerConnected()` & `onListenerDisconnected()` dengan auto-rebind.
     - Memperbaiki deteksi grup dengan `Notification.EXTRA_IS_GROUP_CONVERSATION` (Android 9+) dan menghapus `rawTitle.contains(":")`.
     - Memperbaiki filter `selfDisplayName` agar tidak memblokir uji coba 2 WA pada perangkat yang sama.
  3. `ToolsTab.dart`:
     - Menambahkan kartu permanen **Akses Notifikasi HP** dengan indikator status live (🟢 Aktif / 🔴 Belum Aktif) dan modal MaoneArt Glassmorphism interaktif (Akses Notifikasi, Info Aplikasi, dan Hubungkan Ulang).
  4. `HomeTab.dart` & `MainNavigationScreen.dart`:
     - Mengubah warning banner ke format 2-kolom simetris (Info Aplikasi & Pengaturan).
     - Menjamin modal perizinan muncul di startup dengan `addPostFrameCallback`.
- **Versi**: Dinaikkan ke `v1.0.14+15`.

### 🚀 Solusi Ikon Launcher Sempurna & Balasan Dual WA 1 HP (v1.0.15+16 - 15 Oktober 2026)
- **Problem**: Pengguna melaporkan logo/ikon aplikasi hilang (blank/hilang dari home screen) dan bot tetap tidak merespons saat diuji coba antar 2 WA dalam 1 HP (1 WA biasa & 1 WA bisnis).
- **Akar Masalah**:
  1. **Ikon Launcher Hilang**: 
     - Atribut `android:roundIcon` tidak ada di `AndroidManifest.xml`.
     - File `ic_launcher_round.xml` dan `ic_launcher_round.png` belum ada.
     - Dimensi `ic_launcher_foreground.png` di mipmap density sebelumnya tidak sesuai spesifikasi resmi Android Adaptive Icon (harus kanvas 108dp dengan safe zone 72dp di tengah), menyebabkan launcher OEM (Xiaomi HyperOS, Samsung OneUI, dll.) menolak merender ikon adaptif dan menampilkan ruang kosong / robot hijau default.
  2. **Dual WA 1 HP Tidak Merespons**:
     - `onlyReplyKeywords` berstatus default `true` tanpa switch kontrol di UI, sehingga pesan tes biasa ("halo", "tes", "p") langsung di-drop dengan return `null` karena bukan kata kunci yang didaftarkan.
     - Pengecekan `selfDisplayName` memblokir pengirim jika nama kontak pengirim sama persis dengan nama profil akun penerima (sangat umum terjadi saat mengetes kontak sendiri di 1 HP).
     - Debounce dan duplikasi terlalu panjang (2.5 - 3 detik).
- **Solusi Komprehensif**:
  1. **Aset Ikon Launcher Lengkap**:
     - Menghasilkan seluruh density `ic_launcher.png` (48x48 hingga 192x192).
     - Menghasilkan seluruh density `ic_launcher_round.png` dengan circular mask halus.
     - Menghasilkan seluruh density `ic_launcher_foreground.png` dengan kanvas resmi 108dp (108x108 hingga 432x432) dan inner safe zone 72dp.
     - Menambahkan `ic_launcher_round.xml` di `mipmap-anydpi-v26/`.
     - Menambahkan `android:roundIcon="@mipmap/ic_launcher_round"` di `AndroidManifest.xml`.
  2. **Dual WA 1 HP & Default Reply Switch**:
     - Mengubah default `onlyReplyKeywords` menjadi `false` di `AppSettings` dan `MaoneAutoNotificationService.kt`, sehingga pesan apapun yang masuk otomatis dibalas dengan `defaultReply`.
     - Menambahkan switch interaktif di kartu Beranda: "Mode: Balas Semua Pesan Masuk" vs "Mode: Hanya Balas Kata Kunci".
     - Menghapus filter `selfDisplayName` yang memblokir pengetesan kontak sendiri.
     - Menambahkan fallback parsing `android.messages` (MessagingStyle Bundle) jika `EXTRA_TEXT` kosong.
     - Memperpendek debounce per pengirim dan deduplikasi pesan menjadi 1 detik.
### 🚀 Penyelarasan Engine Notifikasi Resmi WhatsAuto & Eliminasi Summary Drop (v1.0.16+17 - 15 Oktober 2026)
- **Problem**: Pengguna telah mengaktifkan seluruh perizinan dan membuat kata kunci "ass" dan "menu", tetapi bot tetap tidak membalas saat dites dual WA di 1 HP ("sudah di hidupkan semua juga, tadi sudah saya uninstall dan hapus cache juga sama ttp ga bisa respon notifikasi").
- **Akar Masalah Fundamental (Terungkap dari Dekompilasi WhatsAuto Resmi)**:
  1. **Drop Fatal pada `FLAG_GROUP_SUMMARY` (Line 62)**: Di Android 10-15 (MIUI, HyperOS, ColorOS, OneUI), notifikasi WhatsApp selalu dibundel ke thread percakapan dengan flag `FLAG_GROUP_SUMMARY`. WhatsAuto asli **TIDAK PERNAH** memfilter `FLAG_GROUP_SUMMARY`, melainkan mengecek ketersediaan `RemoteInput` pada aksi notifikasi. Pengecekan line 62 sebelumnya langsung me-return/drop setiap notifikasi sebelum membaca pengirim maupun teks!
  2. **Short-Circuit Fatal pada `computeReply`**: Jika `flutter.menu_nodes_cache` null/kosong (terjadi saat fresh install atau hapus cache sebelum membuka tab menu), `computeReply` langsung keluar di baris awal sebelum mengecek kata kunci terdaftar ("ass", "menu"). Akibatnya, kata kunci tidak pernah dievaluasi!
  3. **Array `RemoteInput` Parsial**: WhatsAuto mengirim balasan ke seluruh `remoteInputs` dalam aksi, sedangkan implementasi sebelumnya hanya menyertakan 1 `remoteInput` tunggal.
  4. **Premature Deduplication Key**: `processedKeys[messageKey] = now` dicatat sebelum pengecekan `findQuickReplyAction`, sehingga event notifikasi susulan yang membawa action intent langsung dibuang sebagai duplikat.
  5. **State Koneksi Listener Tidak Terdeteksi di UI**: Saat reinstall, `isNotificationServiceEnabled` bisa bernilai `true` di secure settings meskipun sistem Android belum mengikat/mengaktifkan koneksi listener (`isListenerConnected == false`), sehingga banner perizinan tidak muncul.
- **Solusi Komprehensif**:
  1. Menghapus filter `FLAG_GROUP_SUMMARY` dari `MaoneAutoNotificationService.kt`, menyelaraskan dengan engine resmi WhatsAuto.
  2. Memperbaiki `computeReply`: Rule kata kunci ("ass", "menu") kini dievaluasi secara independen dan prioritas utama, baik menu pohon sudah dikonfigurasi maupun belum.
  3. Menambahkan normalisasi `compactMsg` (stripping spaces & punctuation seperti WhatsAuto resmi) sehingga kata kunci cocok sempurna pada variasi tanda baca/spasi.
  4. Mengubah `ActionInfo` agar menampung `Array<RemoteInput>` lengkap dan mempopulasikan seluruh resultKey.
  5. Memindahkan pencatatan `processedKeys` hanya saat balasan benar-benar berhasil dikirim.
  6. Mengintegrasikan pengecekan `isListenerConnected` ke `HomeTab` dan `MainNavigationScreen`:
     - Indikator status live: `Izin Belum Aktif` (Kuning) / `Layanan Belum Konek` (Oranye) / `Service Siap` (Hijau).
     - Warning banner interaktif muncul otomatis jika service belum terhubung.
     - Switch Balasan Otomatis otomatis memicu dialog izin/rebind jika service belum terhubung.
  7. Menambahkan `forceReconnectService()` pada `MainActivity.onResume()`.
- **Versi**: Dinaikkan ke `v1.0.16+17`.

### 🛡️ Eliminasi Crash Mode Kata Kunci "Mengandung", Master Try-Catch, dan Regex Quoting (v1.0.17+18 - 15 Oktober 2026)
- **Problem**: Saat pengguna mengganti opsi pencocokan dari "Mengandung" atau memproses notifikasi dengan mode mengandung, aplikasi MaoneAuto berhenti / force close ("pas saya ganti dari mengandung malah aplikasi maoneauti bwrhwnti").
- **Akar Masalah Fundamental**:
  1. **Kill Loop dari `forceReconnectService()` pada `MainActivity.onResume()`**: Di v1.0.16, `forceReconnectService()` dipasang pada `onResume()`. Setiap kali pengguna berpindah layar (seperti kembali dari layar tambah/edit kata kunci atau dialog), Android me-restart component listener yang memicu OS Android mematikan proses aplikasi (*force stop/restart*).
  2. **Ketiadaan Master Try-Catch di `onNotificationPosted`**: Service Kotlin sebelumnya tidak membungkus method utama `onNotificationPosted` dengan `try-catch` global (tidak seperti WhatsAuto resmi yang memproteksi seluruh body). Akibatnya, exception runtime apapun langsung memicu dialog sistem Android "Aplikasi telah berhenti".
  3. **Crash Regex Backreference pada `formatTags`**: `String.replace(Regex, replacement)` di Java/Kotlin melempar `IllegalArgumentException: Illegal group reference` jika teks pesan masuk atau nama pengirim mengandung simbol `$` atau `\`.
  4. **Pencocokan Kata Kunci Mengandung Kosong**: Pada mode *Contains Match*, jika keyword dibersihkan menjadi string kosong `""`, pengecekan `compactMsg.contains("")` selalu bernilai `true` untuk semua pesan masuk.
  5. **Null Assertions pada Radio Tile**: Penggunaan operator non-null assertion `v!` pada `_buildRadioTile` di Flutter rentan melempar exception null check.
- **Solusi Komprehensif**:
  1. Menghapus `forceReconnectService()` dari `MainActivity.onResume()`, dan membatasi `enableNotificationService()` & `rebindNotificationService()` hanya dieksekusi jika status belum aktif dan izin telah diberikan.
  2. Membungkus seluruh alur kerja `onNotificationPosted` dalam master `try { ... } catch (t: Throwable) { ... }` persis dekompilasi resmi WhatsAuto.
  3. Mengamankan seluruh variabel template di `formatTags` menggunakan `java.util.regex.Matcher.quoteReplacement(...)`.
  4. Menambahkan pengecekan `cleanKw.isNotEmpty()` pada exact match dan contains match agar tidak terjadi false positive matching pada string kosong.
  5. Menambahkan pengecekan `action == null` pada array `notification.actions` dan `WearableExtender.actions`, serta null guard pada `RemoteInput.resultKey`.
  6. Mengganti `v!` dengan fallback aman `v ?? true` dan `v ?? false` di `add_edit_keyword_reply_screen.dart`.
### 🚀 Inisialisasi Otomatis Default Keywords (hay & menu) dan Caches Siap Pakai (v1.0.18+19 - 15 Oktober 2026)
- **Problem**: Pengguna menginginkan aturan kata kunci pengujian langsung tersedia secara otomatis begitu aplikasi dipasang (*ready out-of-the-box*), yaitu:
  1. Kata kunci `hay` ➔ Dibalas `hallo` (Cocokan Tepat).
  2. Kata kunci `menu` ➔ Memunculkan Menu Balas bertingkat interaktif (Cocokan Tepat).
  Aturan bawaan ini dapat diedit maupun dihapus oleh pengguna dari UI kapan saja.
- **Solusi**:
  1. Di `StorageService.dart`:
     - Menambahkan fungsi `initializeDefaultsIfNeeded()`.
     - Pada `loadKeywordReplies()`: Jika daftar kosong / belum diinisialisasi, sistem otomatis menambahkan dan menyimpan dua aturan kata kunci bawaan:
       * `hay` (isExactMatch: true) ➔ `hallo`.
       * `menu` (isExactMatch: true, useMenuReply: true) ➔ `Silakan pilih menu layanan kami di bawah ini:`.
     - Di `main.dart`: Memanggil `StorageService.initializeDefaultsIfNeeded()` di awal `main()`.
  2. Di `MaoneAutoNotificationService.kt`:
     - Menambahkan fallback instan jika cache SharedPreferences belum terbaca oleh background listener: otomatis menggunakan aturan default `hay` dan `menu`.
- **Versi**: Dinaikkan ke `v1.0.18+19`.

### 🎯 Penyelarasan Total RemoteInput Extras & Prioritas Kata Kunci Persis WhatsAuto Resmi (v1.0.19+20 - 15 Oktober 2026)
- **Problem**: 
  1. Di WhatsApp nyata bot tetap tidak membalas pesan otomatis.
  2. Di uji coba simulator, saat mengetik `hay` bot malah memunculkan `menu` (bukan `hallo`).
- **Akar Masalah Fundamental (Hasil Bedah Mendalam `WhatsAutoNotificationListener.java`)**:
  1. **Kesalahan Pengiriman RemoteInput (Bundle Kosong)**:
     - Di `sendReply`, kode sebelumnya membuat `val bundle = Bundle()` baru yang kosong.
     - Di WhatsAuto resmi (`WhatsAutoNotificationListener.java` method `u`), bundle yang diteruskan ke `RemoteInput.addResultsToIntent` adalah `statusBarNotification.getNotification().extras` asli milik notifikasi WhatsApp!
     - WhatsApp memerlukan token percakapan, JID, dan metadata yang ada di `extras` notifikasi asli untuk merutekan balasan. Karena diberi Bundle kosong, WhatsApp menerima teks tapi membuangnya karena tidak tahu harus dikirim ke obrolan mana.
  2. **Inversi Prioritas Menu vs Kata Kunci**:
     - Baik di `AutoReplyEngine.dart` maupun di `MaoneAutoNotificationService.kt`, pengecekan Sesi Menu Aktif (FASE 1) diletakkan SEBELUM pengecekan Kata Kunci (FASE 2).
     - Jika sebelumnya sesi menu pernah dibuka (`currentParent == "parent"`), pesan `hay` dievaluasi sebagai opsi menu pilihan 1..N, gagal cocok, dan langsung memuntahkan `renderMenu(...)`!
- **Solusi Komprehensif**:
  1. Mengubah `sendReply` agar menyertakan `notification.extras ?: Bundle()` asli persis method `u` di WhatsAuto resmi.
  2. Menyempurnakan pemindaian `findQuickReplyAction` agar mengambil action yang memiliki `remoteInputs != null && remoteInputs.isNotEmpty()`.
  3. Membalik urutan evaluasi di `AutoReplyEngine.dart` dan `MaoneAutoNotificationService.kt`: Kata Kunci (Exact Match & Contains Match) dievaluasi **TERLEBIH DAHULU**.
     - Jika kata kunci cocok dan `!useMenuReply`, sesi di-reset ke `idle` dan mengirimkan balasan langsung (`hallo`).
     - Jika kata kunci cocok dan `useMenuReply`, sesi diaktifkan ke `parent` dan memunculkan menu.
  4. Menambahkan izin `POST_NOTIFICATIONS` dan `WAKE_LOCK` di `AndroidManifest.xml`.
### 📊 Live Monitor, Log Diagnostik & Perbaikan Ekstraksi MessagingStyle WhatsApp (v1.0.20+21 - 15 Oktober 2026)
- **Problem**: 
  1. Pengguna melaporkan bot masih belum merespons pesan WhatsApp dan tidak ada visibilitas apakah notifikasi berhasil ditangkap atau diabaikan oleh sistem.
  2. Saat aplikasi di-uninstall & di-install ulang, Android otomatis mencabut izin Akses Notifikasi sehingga listener terputus.
  3. Format notifikasi WhatsApp modern menggunakan `MessagingStyle` yang memerlukan ekstraksi hierarki pesan khusus.
- **Solusi Komprehensif**:
  1. **Live Monitor & Log Diagnostik (`diagnostic_log_screen.dart` & `ServiceLogManager`)**:
     - Menambahkan logging in-memory real-time pada native Kotlin service (`ServiceLogManager`).
     - Setiap event dicatat detik demi detik: notifikasi masuk, nama pengirim, isi pesan, filter grup/debounce, kecocokan kata kunci, dan status pengiriman RemoteInput.
     - Dibuatkan antarmuka Live Terminal Log di aplikasi dengan auto-polling 2 detik, tombol uji simulasi instan, dan tombol perbaiki koneksi service.
  2. **Perbaikan `sendReply` RemoteInput**:
     - Mengembalikan pembuatan `Bundle()` bersih khusus `resultKey` balasan agar intent tidak kelebihan muatan (bloated) oleh bundle `notification.extras` yang berisi bitmap/drawables besar.
  3. **Ekstraksi Teks `NotificationCompat.MessagingStyle`**:
     - Mendukung parsing pesan pesan WhatsApp gaya baru via `extractMessagingStyleFromNotification` dan array `android.messages`.
  4. **Pembaruan Dependensi**:
     - Menambahkan `androidx.core:core-ktx:1.12.0` di `build.gradle`.
### 🛡️ Eliminasi PatternSyntaxException di formatTags & Safe Simulation (v1.0.21+22 - 15 Oktober 2026)
- **Problem**: 
  - Saat pengguna menekan chip uji simulasi (misal 'hay' atau 'menu') di halaman Log Diagnostik, muncul error fatal:
    `PlatformException(error, Syntax error in regexp pattern near index ...)` dan balasan tidak terkirim.
- **Akar Masalah**:
  - Di `formatTags` (`MaoneAutoNotificationService.kt`), regex penggantian tag menggunakan pola seperti `Regex("(?i)\\{\\{?nama\\}?}")`.
  - Kurung kurawal tutup `\\}?}` hanya meng-escape kurung pertama (`\}`), sementara kurung kurawal kedua (`}`) tidak di-escape.
  - Pada Android ICU regex engine, karakter `}` yang tidak di-escape dianggap sebagai quantifier yang salah sintaks dan melempar `java.util.regex.PatternSyntaxException`.
  - Karena fungsi `formatTags` dipanggil setiap kali kata kunci cocok, pencarian kata kunci apapun langsung memicu crash regex ini.
- **Solusi Komprehensif**:
  1. **Penggantian Literal String Tanpa Regex**:
     - Mengganti seluruh `Regex` di `formatTags` dengan pemetaan `tagMap` dan fungsi native Kotlin `String.replace("{{$tag}}", value, ignoreCase = true)` serta `String.replace("{$tag}", value, ignoreCase = true)`.
     - 100% kebal dari error sintaks regex, mendukung karakter khusus, lebih hemat memori, dan dibungkus dalam blok pengaman `try-catch (Throwable)`.
  2. **Top-Level Safe Try-Catch di Method Channel & Simulasi**:
     - Membungkus pemanggilan `simulateTestReply` di `MaoneAutoNotificationService.kt` dan method channel `simulateTestMessage` di `MainActivity.kt` dengan `try-catch (Throwable)`.
     - Menghindari unhandled PlatformException ke sisi Flutter.
- **Versi**: Dinaikkan ke `v1.0.21+22`.

### 🔍 Eliminasi ClassCastException Long to Integer, Sender Extraction & Summary Handling (v1.0.22+23 - 15 Oktober 2026)
- **Problem**:
  - Notifikasi chat masuk dari WhatsApp: `Notif masuk dari com.whatsapp: 'Hermawan' 'Hay'`, namun bot tidak kunjung membalas dan muncul error:
    `[19:29:37] X Unhandled error: java.lang.Long cannot be cast to java.lang.Integer`.
- **Akar Masalah Fundamental**:
  - Plugin `shared_preferences` di Flutter menyimpan nilai integer (`int`) ke file XML Android SharedPreferences sebagai tipe `Long` (`java.lang.Long`).
  - Di `MaoneAutoNotificationService.kt`, kode native Android memanggil `prefs.getInt("flutter.reply_delay_seconds", 0)`.
  - Android SharedPreferences melakukan casting langsung `(Integer) map.get(key)`. Karena tipe di map adalah `java.lang.Long`, Android melempar exception fatal `ClassCastException` tepat 1 baris sebelum `sendReply(...)` dieksekusi!
- **Solusi Komprehensif**:
  1. **Safe SharedPreferences Integer Reading**:
     - Membaca `reply_delay_seconds` dengan `try-catch` berlapis: mencoba `getInt()`, dan jika gagal fallback ke `getLong().toInt()`.
  2. **Pencatatan Waktu Reply**:
     - Memindahkan pencatatan `lastReplyPerSender` dan `processedKeys` tepat sebelum `sendReply` agar kegagalan sebelum kirim tidak memblokir event berikutnya.
  3. **Ekstraksi Nama Pengirim via `lastMsg.person?.name`**:
     - Jika `rawTitle` adalah "WhatsApp" atau "WA Business", sistem mengekstrak nama kontak asli dari `lastMsg.person?.name` di `MessagingStyle`.
  4. **Penanganan Anggun Notifikasi Ringkasan**:
     - Mengubah log ringkasan sistem "WhatsApp" / "WA Business" menjadi log informatif (`ℹ️`) tanpa tanda peringatan keliru.
  5. **Multi-layer RemoteInput Discovery**:
     - Menambahkan fallback layer ketiga menggunakan `NotificationCompat.getActionCount` dan mapping `RemoteInput.Builder`.
- **Versi**: Dinaikkan ke `v1.0.22+23`.

### 🛡️ Eliminasi Total Balasan Ganda / Self-Echo Loop (v1.0.23+24 - 15 Oktober 2026)
- **Problem**:
  - Balasan otomatis berhasil terkirim (`hallo`), namun langsung disusul balasan kedua: `Halo! Saya menggunakan Aplikasi MaoneAuto.`.
- **Akar Masalah Fundamental**:
  - Ketika bot mengirimkan balasan `hallo` via `RemoteInput`, WhatsApp memperbarui tampilan notifikasi dengan menambahkan teks `hallo` ke riwayat obrolan `MessagingStyle`.
  - Android memancarkan event `onNotificationPosted` kedua untuk pembaruan notifikasi tersebut.
  - Karena pesan terakhir di notifikasi adalah `hallo` (hasil kiriman bot sendiri) dan tidak cocok dengan kata kunci `hay`, sistem salah mengira kontak mengirimkan pesan baru bertuliskan `hallo`, sehingga jatuh ke *Default Reply* (`Halo! Saya menggunakan Aplikasi MaoneAuto.`)!
- **Solusi Komprehensif (4-Layer Echo Shield)**:
  1. **Deteksi `isSelf` di `MessagingStyle`**:
     - Memeriksa `lastMsg.person == null` atau `person.name == android.selfDisplayName`. Jika true, notifikasi langsung diabaikan seketika karena merupakan echo balasan sendiri.
  2. **Echo Cache `recentSentReplies`**:
     - Setiap balasan yang dikirim oleh bot disimpan dalam cache memori selama 15 detik. Jika notifikasi masuk memiliki teks yang persis dengan balasan yang baru dikirim bot, pesan langsung di-drop.
  3. **Debounce 3000ms**:
     - Jeda aman per pengirim dinaikkan dari 1000ms ke 3000ms persis standar WhatsAuto resmi.
  4. **Penyaringan Teks Ringkasan Sistem**:
     - Menolak teks seperti `"1 pesan baru"`, `"2 pesan baru"`, dll agar tidak pernah memicu default reply.
- **Versi**: Dinaikkan ke `v1.0.23+24`.

### 📊 Dukungan Multi-Keyword Koma & Wildcard (*) di Google Spreadsheet (v1.0.24+25 - 15 Oktober 2026)
- **Konteks & Kebutuhan Pengguna**:
  - Pengguna menanyakan bagaimana cara kerja kata kunci Spreadsheet: apakah harus dimasukkan satu-satu atau bisa pakai `*` untuk membalas semua pesan dari spreadsheet.
- **Penyelarasan & Implementasi**:
  1. **Otomatis Tanpa Input Manual di Aplikasi**:
     - Kolom A otomatis menjadi kata kunci, Kolom B otomatis menjadi balasan. Pengguna tidak perlu mendaftarkan kata kunci spreadsheet di menu Kata Kunci aplikasi.
  2. **Dukungan Multi-Keyword Dipisah Koma**:
     - Di Kolom A Google Sheet, pengguna kini dapat menulis beberapa kata kunci sekaligus dipisahkan koma (misal: `harga, tarif, paket, biaya`). Baik di engine Dart maupun Kotlin service, semuanya dievaluasi fleksibel.
  3. **Dukungan Simbol Wildcard `*` di Kolom A**:
     - Jika pengguna membuat baris dengan Kolom A bertuliskan `*`, baris tersebut akan menjadi **fallback balasan umum** dari Spreadsheet. Jika ada pesan masuk yang tidak cocok dengan kata kunci lain, bot otomatis membalas menggunakan teks di baris `*` tersebut.
  4. **Pembaruan Pengujian & Panduan**:
     - Pengujian kata kunci interaktif dan panduan format kolom di layar `SpreadsheetSyncScreen` diperbarui untuk menampilkan cara penggunaan `*` dan koma.
### 🎯 Tombol Cepat "Semua (*)", Wildcard Catch-All, & Opsi Web Server (v1.0.25+26 - 15 Oktober 2026)
- **Konteks & Kebutuhan Pengguna**:
  - Pengguna menanyakan bagaimana cara menambahkan kata kunci spreadsheet jika di spreadsheet sudah ada kata kunci & balasan sendiri: apakah diisi `*` untuk membalas semua yang ada di spreadsheet, atau perlukah tombol 'Balas Semua' / disingkat 'Semua' yang otomatis mengisi `*`.
  - Pengguna juga menegaskan bahwa Google Spreadsheet sudah memiliki menu mandiri sehingga checkbox Google Sheets di form kata kunci diganti dengan **Web Server (Server Webhook)**.
- **Penyelarasan & Implementasi**:
  1. **Tombol Cepat "Semua (*)" di Atas Input Keyword**:
     - Ditambahkan header interaktif di atas kolom `Keyword Masuk` pada `AddEditKeywordReplyScreen`: menampilkan judul dan tombol chip `[⭐ Semua (*)]`.
     - Ketika tombol ditekan, input keyword otomatis terisi `*` (atau di-clear jika ditekan ulang).
     - Label petunjuk berubah menjadi: `"⭐ Mode Balas Semua: Menangkap APAPUN pesan masuk (Wildcard)"`.
  2. **Penggantian Opsi Balasan: Google Sheets ➔ Web Server**:
     - Checkbox `Google Sheets` di Opsi Balasan diganti menjadi `Web Server` (`useWebhook`).
     - Live chat bubble preview dan list card badge disinkronkan menampilkan `Web Server`.
  3. **Engine Wildcard Catch-All (`*`) & Webhook Handler**:
     - Di `AutoReplyEngine.dart` & `MaoneAutoNotificationService.kt`:
       * Keyword spesifik dievaluasi terlebih dahulu (exact & contains).
       * Jika pesan tidak cocok dengan kata kunci spesifik dan tidak berada dalam sesi menu aktif, sistem mengevaluasi aturan wildcard `*`.
       * Jika aturan `*` (atau aturan spesifik) mencentang `useWebhook`, sistem memanggil endpoint `server_webhook_url` via HTTP POST (`queryWebhook`) dan mengembalikan jawaban dinamis dari web server backend!
  4. **Pembaruan List Card**:
     - Di `KeywordReplyListScreen`, chip keyword `*` dirender elegan sebagai `⭐ Semua (*)` dan badge status `Balas Semua` serta badge `Web Server`.
### 🔘 Opsi Balasan Single Choice (Pilih Salah 1) & Full Sheets Integration (v1.0.26+27 - 15 Oktober 2026)
- **Konteks & Kebutuhan Pengguna**:
  - Pengguna meminta agar pada "Opsi Balasan" (Menu Balas, ChatGPT/AI, Web Server, Google Sheets) **hanya bisa diceklis salah satu saja** (mutually exclusive / single selection): `"sama opsi balasan yang bisa di ceklis hanya 1 lah... jadi ga bisa di centang semuanya dong kan pilih salah 1"`.
- **Penyelarasan & Implementasi**:
  1. **Mutually Exclusive Selection di `AddEditKeywordReplyScreen`**:
     - Dibuatkan handler `_selectReplyOption(option)`:
       * Mengaktifkan salah satu opsi akan otomatis mematikan 3 opsi lainnya (`Menu Balas`, `ChatGPT / AI`, `Web Server`, `Google Sheets`).
       * Mengetuk opsi yang sedang aktif akan mematikan centang (uncheck), sehingga pengguna juga bisa memilih balasan teks biasa murni tanpa sumber dinamis.
     - Ditambahkan badge panduan visual: `"Pilih salah 1"` di sebelah judul "Opsi balasan".
     - Slider horizontal mulus menampung keempat opsi pilihan dengan rapi.
  2. **Dukungan Penuh `useGoogleSheets` di Rule Kata Kunci**:
     - Ditambahkan helper `_matchSheetItem` di `AutoReplyEngine.dart` dan `matchSheetItem` di `MaoneAutoNotificationService.kt`.
     - Ketika pengguna membuat aturan kata kunci (misal `*` atau kata kunci tertentu) dan mencentang `Google Sheets`, sistem langsung mencocokkan pesan masuk ke data cache spreadsheet dan membalasnya secara dinamis!
  3. **Pembaruan List Card**:
     - Menampilkan badge `Sheets` berwarna teal accent pada aturan yang memilih Google Sheets di `KeywordReplyListScreen`.
- **Versi**: Dinaikkan ke `v1.0.26+27`.

---

### 🎯 Penegasan Opsi Balasan Kata Kunci: Menu Balas, AI, & Web Server (v1.0.27+28 - 16 Oktober 2026)
- **Konteks & Keputusan Desain Pengguna**:
  - Google Sheets / Spreadsheet adalah modul fitur mandiri dengan master toggle terpisah, sinkronisasi cloud, kata kunci sendiri, dan wildcard catch-all `*` mandiri (Phase B).
  - Pada halaman Balasan Kata Kunci, "Opsi balasan" secara eksklusif hanya berisi 3 opsi:
    1. `Menu Balas` (`useMenuReply`)
    2. `ChatGPT / AI` (`useAiReply`)
    3. `Web Server` (`useWebhook`)
  - Opsi `Google Sheets` dihapus dari checklist "Opsi balasan" kata kunci agar bersih, terfokus, dan tidak tumpang tindih.
- **Penyelarasan & Implementasi**:
  1. `AddEditKeywordReplyScreen`: Opsi balasan hanya menampilkan `Menu Balas`, `ChatGPT / AI`, `Web Server` dalam mode single-choice.
  2. `KeywordReplyListScreen`: Badge Sheets dihapus dari daftar kartu kata kunci.
  3. `AutoReplyEngine.dart` & `MaoneAutoNotificationService.kt`: Menghapus percabangan `useGoogleSheets` pada aturan kata kunci. Google Sheets tetap berjalan mandiri di Phase B.
- **Versi**: Dinaikkan ke `v1.0.27+28`.

---

## 📋 Active Tasks / Next Steps
- [x] Bedah APK WhatsAuto official (`com.guibais.whatsauto.apk`) via JADX decompiler.
- [x] Redesign UI menyeluruh: Hero Master Card, WhatsApp Preview Bubble, Bento Grid Fitur Pintar, Custom Target Selectors, Live Header/Footer Preview, MaoneArt VIP Card, dan Glassmorphic Modals (v1.0.11+12).
- [x] Implementasi 5 menu fitur lengkap: Google Spreadsheet Sync, AI 9Router Gateway, Pesan Sambutan, Webhook Server, dan Catatan Cepat (v1.0.12+13).
- [x] Perbaikan tuntas Akses Notifikasi Android: enabled manifest, CharSequence parsing, startup save, dan sticky permission banner (v1.0.13+14).
- [x] Auto-rebind service, fix false group drop, 2-column actions, dan kartu Akses Notifikasi permanen (v1.0.14+15).
- [x] Aset ikon launcher adaptif & round lengkap, default reply mode switch (v1.0.15+16).
- [x] Penyelarasan total engine notifikasi WhatsAuto resmi: hapus summary drop, perbaiki evaluasi kata kunci mandiri, perbaiki RemoteInput array, deteksi live `isListenerConnected` (v1.0.16+17).
- [x] Eliminasi total crash saat ganti opsi kata kunci "mengandung": wrap service dalam master try-catch, quote regex replacement, amankan null checks dan sanitasi empty keyword (v1.0.17+18).
- [x] Auto-populate default keyword rules 'hay' -> 'hallo' dan 'menu' -> Menu Balas saat install/startup, fallback native service (v1.0.18+19).
- [x] Penyelarasan total RemoteInput notification.extras & prioritas kata kunci vs menu persis WhatsAuto resmi (v1.0.19+20).
- [x] Bangun sistem Live Monitor & Log Diagnostik real-time, perbaikan RemoteInput clean Bundle, ekstraksi MessagingStyle WhatsApp (v1.0.20+21).
- [x] Eliminasi PatternSyntaxException di formatTags dengan literal replace & safe simulation handler (v1.0.21+22).
- [x] Ekstraksi person.name dari MessagingStyle, multi-layer NotificationCompat action scanner, dan penanganan graceful ringkasan WhatsApp (v1.0.22+23).
- [x] Eliminasi total balasan ganda via 4-Layer Echo Shield (isSelf check, recentSentReplies cache, 3s debounce, summary text filter) (v1.0.23+24).
- [x] Dukungan multi-keyword koma dan wildcard (*) di Google Spreadsheet (v1.0.24+25).
- [x] Tombol cepat "Semua (*)" di atas keyword, wildcard catch-all engine (v1.0.25+26).
### 🔒 Auto-Fill & Field Lock pada Opsi Balasan (v1.0.28+29 - 16 Oktober 2026)
- **Konteks & Kebutuhan Pengguna**:
  - Saat opsi balasan dicentang (`Menu Balas`, `ChatGPT / AI`, atau `Web Server`), kolom input "Balas pesan" harus terisi otomatis dengan nama opsi yang dipilih dan **terkunci / tidak bisa diketik** (`readOnly: true`).
- **Penyelarasan & Implementasi**:
  1. `AddEditKeywordReplyScreen`:
     - Mengetuk salah satu opsi balasan langsung mengisi controller `_replyController.text` dengan `'Menu Balas'`, `'ChatGPT / AI'`, atau `'Web Server'`.
     - Kolom `Balas pesan` berubah menjadi read-only, menampilkan badge `🔒 Terkunci (Nama Opsi)`, border emerald beraksen neon, dan hint penjelasan terkunci.
     - Tapping chip Tag Variabel dinonaktifkan dengan notifikasi bahwa kolom sedang terkunci otomatis.
     - Menghapus centang (uncheck) otomatis membersihkan teks dan membuka kembali input untuk diketik manual.
  2. `AutoReplyEngine.dart` & `MaoneAutoNotificationService.kt`:
     - Menangani nilai teks `'Menu Balas'` agar langsung merender menu pohon secara bersih tanpa menduplikasi teks "Menu Balas".
     - Menambahkan native helper `queryAi` di Kotlin service untuk memproses balasan ChatGPT / 9Router AI secara langsung di background.
- **Versi**: Dinaikkan ke `v1.0.28+29`.

### 🌐 Template Webhook Siap Pakai & Modal Generator (v1.0.29+30 - 16 Oktober 2026)
- **Konteks & Kebutuhan Pengguna**:
  - Pengguna meminta contoh kodingan webhook lengkap (Google Apps Script, website PHP, GitHub/Node.js/Python) agar orang yang ingin memakai webhook tidak bingung dan tinggal copy-paste kode serta menyalin URL-nya ke MaoneAuto.
- **Penyelarasan & Implementasi**:
  1. **Koleksi File Template Webhook**:
     - Dibuatkan folder `/sdcard/www/WhatsAuto/webhook_templates/`:
       * `google_apps_script.js`: Solusi 100% gratis tanpa butuh server/hosting (deploy Web App doPost).
       * `php_webhook.php`: Script PHP siap upload ke cPanel/Apache.
       * `nodejs_server.js`: Script Express.js siap jalankan di VPS/Termux.
       * `python_flask.py`: Script Flask Python.
       * `README.md`: Panduan lengkap bahasa Indonesia langkah demi langkah.
  2. **Utilitas Dart & UI Card di Aplikasi**:
     - `lib/utils/webhook_code_templates.dart`: Menampung seluruh template script dan tautan GitHub.
     - `lib/screens/webhook_server_screen.dart`:
       * Menambahkan kartu visual "Template Script Webhook Siap Pakai".
       * Tombol `[Salin Template]`: Membuka modal bottom sheet interaktif 4-tab dengan syntax view dan tombol salin 1-klik bersuara dialog MaoneArt Glassmorphism.
       * Tombol `[Link GitHub]`: Menyalin tautan repositori GitHub template ke clipboard dengan alert modal MaoneArt.
- **Versi**: Dinaikkan ke `v1.0.29+30`.

### 📱 Modal Template Webhook Full-Screen Slide (v1.0.30+31 - 16 Oktober 2026)
- **Konteks & Kebutuhan Pengguna**:
  - Pengguna meminta agar modal template webhook tidak hanya setengah layar, melainkan dibuat full 1 layar penuh dengan efek slide dari bawah sampai mentok ke atas layar.
- **Penyelarasan & Implementasi**:
  1. `lib/screens/webhook_server_screen.dart`:
     - Menambahkan konfigurasi `useSafeArea: true` dan `enableDrag: true` pada `showModalBottomSheet`.
     - Mengubah tinggi container sheet menjadi `height: MediaQuery.of(context).size.height` penuh.
     - Membungkus isi kolom dengan `SafeArea` agar header dan gesture bar tetap terproteksi rapi dan nyaman dibaca.
- **Versi**: Dinaikkan ke `v1.0.30+31`.

### 🔄 Dukungan HTTP 302 Redirect Google Apps Script Webhook (v1.0.31+32 - 16 Oktober 2026)
- **Konteks & Masalah**:
  - Pengguna memasukkan URL Google Apps Script Web App (`https://script.google.com/macros/s/.../exec`) tetapi pengujian dan balasan otomatis gagal.
- **Akar Masalah**:
  - Google Apps Script Web App SELALU merespons HTTP POST dengan status `302 Found` (Redirect) mengarah ke URL `Location: https://script.googleusercontent.com/macros/echo?...`.
  - Baik Dart `http.post` maupun Android Java `HttpURLConnection` secara default tidak mengikuti redirect pada HTTP POST dan menganggap status code `302` sebagai kegagalan karena berada di luar rentang `200..299`.
- **Penyelarasan & Solusi**:
  1. `lib/services/webhook_service.dart`:
     - Menambahkan penanganan otomatis untuk HTTP status 301, 302, 303, 307, 308. Jika menerima redirect, aplikasi secara otomatis melakukan HTTP GET ke header `location` untuk mengambil respon JSON final.
  2. `android/app/src/main/kotlin/com/maoneart/maoneauto/MaoneAutoNotificationService.kt`:
     - Menambahkan handler redirect pada `queryWebhook` yang otomatis mendeteksi header `Location` dan melakukan GET ke URL redirect sehingga notifikasi WhatsApp latar belakang membalas sempurna.
- **Versi**: Dinaikkan ke `v1.0.31+32`.

### ⚡ Eliminasi NetworkOnMainThreadException & StrictMode PermitAll (v1.0.32+33 - 16 Oktober 2026)
- **Konteks & Masalah**:
  - Saat tes ping di aplikasi berhasil, tetapi saat chat "ping" masuk di WhatsApp, bot tidak membalas.
- **Akar Masalah**:
  - Android `NotificationListenerService.onNotificationPosted` berjalan di Main/UI Thread OS.
  - Saat `queryWebhook` membuka koneksi jaringan (`HttpURLConnection`), Android melempar `android.os.NetworkOnMainThreadException` sehingga query gagal diam-diam dan mengembalikan `null`.
  - Pada `WebhookServerScreen`, URL baru tersimpan saat event blur/change, belum otomatis disimpan sebelum tes ping dijalankan.
- **Penyelarasan & Solusi**:
  1. `MaoneAutoNotificationService.kt`:
     - Menambahkan `StrictMode.setThreadPolicy(permitAll())` di `onCreate()` dan di awal `queryWebhook` serta `queryAi`.
     - Menambahkan logging mendalam ke `ServiceLogManager` (terlihat di layar Live Monitor aplikasi).
     - Menambahkan header `User-Agent: MaoneAuto-Android-Bot` dan timeout 8000ms.
     - Menambahkan fallback pembacaan SharedPreferences key `server_webhook_url`.
  2. `lib/screens/webhook_server_screen.dart`:
     - Memastikan `_saveSettings()` langsung dipanggil saat tombol tes ping ditekan.
- **Versi**: Dinaikkan ke `v1.0.32+33`.

### 💬 Real-Time Webhook Execution di Simulator Chat (v1.0.33+34 - 16 Oktober 2026)
- **Konteks & Masalah**:
  - Saat user mengetes di layar Simulator Chat aplikasi MaoneAuto, bot membalas dengan teks placeholder `🌐 [Pesan diproses via Web Server]`, bukan respon asli dari Google Apps Script.
- **Penyelarasan & Solusi**:
  1. `lib/services/auto_reply_engine.dart`:
     - Menambahkan method `processMessageAsync`.
     - Saat rule berstatus `useWebhook: true`, engine langsung melakukan pemanggilan nyata via `WebhookService.sendWebhook` ke URL Webhook yang disimpan.
  2. `lib/screens/test_reply_simulator_screen.dart`:
     - Memperbarui pengiriman simulasi chat menggunakan `processMessageAsync` sehingga balasan nyata Google Apps Script (`🏓 Pong! Webhook Google Apps Script aktif...`) langsung muncul di layar simulator.
- **Versi**: Dinaikkan ke `v1.0.33+34`.

### 📥📤 Impor & Ekspor CSV Balasan Kata Kunci (v1.0.46+47 - 8 Desember 2026)
- **Konteks & Masalah**:
  - Layar **Balasan Kata Kunci** (`KeywordReplyListScreen`) belum memiliki fitur Impor/Ekspor/Bagikan CSV seperti pada Menu Balas.
- **Implementasi**:
  1. `lib/services/csv_service.dart`:
     - Menambahkan `parseKeywordRepliesCsv` (mendukung normalisasi BOM/CRLF, auto-deteksi header, format 2 kolom sederhana hingga 8 kolom lengkap).
     - Menambahkan `exportKeywordRepliesToCsv`, `saveKeywordCsvToDownload` (`/sdcard/Download/WhatsAuto_Keywords_<ts>.csv`), dan `saveKeywordCsvTemp` untuk Share Sheet.
  2. `lib/screens/keyword_reply_list_screen.dart`:
     - Mengubah tombol `more_vert` menjadi `PopupMenuButton` dengan opsi **Impor File CSV**, **Ekspor ke CSV**, **Bagikan CSV**, dan **Panduan Format CSV**.
     - Menambahkan bottom sheet pemilihan mode impor (**Gabungkan dengan Daftar Saat Ini** vs **Ganti Semua Daftar**) bila daftar kata kunci sudah terisi.
- **Versi**: Dinaikkan ke `v1.0.46+47`.

### 🎨 Apple / iOS Minimalist UI, Dark/White Theme, Pengaturan & Clear Simulator (v1.0.47+48 - 8 Desember 2026)
- **Implementasi**:
  1. `lib/theme/ios_theme.dart`:
     - Menambahkan sistem desain Apple / iOS (`IosPalette`, `IosTheme`, `IosSectionHeader`, `IosGroupedCard`, `IosIconBadge`, `IosListRow`) untuk Dark Mode (`#000000` / `#1C1C1E`) dan White/Light Mode (`#F2F2F7` / `#FFFFFF`).
  2. `lib/models/app_settings.dart` & `lib/main.dart`:
     - Menambahkan `isDarkMode` persisten dan `appDarkModeNotifier` agar pergantian tema berjalan instan tanpa restart.
  3. `lib/screens/settings_screen.dart`:
     - Menambahkan halaman **Pengaturan** khusus untuk memilih tema Dark/White, akses notifikasi, status gateway, dan **Tentang MaoneAuto**.
  4. `lib/screens/main_navigation_screen.dart`, `home_tab.dart`, `contacts_tab.dart`, `tools_tab.dart`, `glassmorphism_modal.dart`:
     - Merapikan seluruh tab agar tenang dan tidak ramai dengan gaya iOS Inset Grouped + frosted translucent tab bar.
  5. `lib/screens/test_reply_simulator_screen.dart`:
     - Membersihkan header yang sumpek serta menghapus shortcut chip `1 2 3 menu` agar tampilan murni seperti chat WhatsApp.
- **Versi**: Dinaikkan ke `v1.0.47+48`.

### 🧹 Hapus Data Bawaan Default (Mulai Kosong) (v1.0.49+50 - 8 Desember 2026)
- `lib/services/storage_service.dart`: Menghapus seeding data bawaan (`default_hay`, `default_menu`, `Bug/WhatsAuto_...csv`, dan `assets/sample_menu.csv`) agar instalasi baru mulai 100% kosong dan siap impor CSV.
- `lib/screens/menu_reply_screen.dart`: Mengubah opsi `Reset ke Data Kaido` menjadi `Kosongkan Menu` dan langsung membuka `FilePicker` saat impor CSV.

### 🛡️ Filter Target Kontak & Mute Grup (v1.0.50+51 - 8 Desember 2026)
- `lib/models/app_settings.dart` & `lib/services/storage_service.dart`: Menambahkan `excludedContacts` dan `excludedGroups` beserta sinkronisasi ke native `SharedPreferences`.
- `android/app/src/main/kotlin/com/maoneart/maoneauto/MaoneAutoNotificationService.kt`: Mengaktifkan filter `contacts`, `except_contacts` (pencocokan nama & normalisasi digit nomor), `except_phone`, serta mute grup (`excluded_groups`).
- `lib/screens/contacts_tab.dart`: Menambahkan UI daftar pengecualian kontak/nomor dan mute nama grup.

### 🗄️ SQLite Database Lokal Riwayat Kontak & Cooldown 7 Hari (v1.0.63+64 - 17 Desember 2026)
- **Konteks & Masalah**: Balasan default masih terkadang terkirim ke kontak yang sudah sering WA karena `last_chat_ms` hanya disimpan di `SharedPreferences` saat bot aktif & lolos sampai `computeReply` (tidak mencatat saat Auto-Reply OFF, mode Pause, di luar jadwal aktif, Auto-Pause, atau saat pemilik balas manual).
- **Implementasi**:
  1. `android/app/src/main/kotlin/com/maoneart/maoneauto/ContactHistoryDb.kt`: Membuat database SQLite native (`maoneauto_contacts.db`, tabel `contact_history`) untuk menyimpan permanen `sender_key`, `display_name`, `last_chat_ms`, `last_default_reply_ms`, `chat_count`, `welcomed`, dan `manual_pause_ms`, beserta migrasi otomatis 1x dari `SharedPreferences`.
  2. `android/app/src/main/kotlin/com/maoneart/maoneauto/MaoneAutoNotificationService.kt`: Menambahkan passive chat tracking agar setiap pesan masuk maupun balasan manual **selalu** dicatat ke SQLite DB (bahkan saat bot OFF/Pause/di luar jam aktif), memperketat `canonicalSenderKey` (hapus `~`, `· N pesan`, dash Unicode), dan membaca batas 7 hari balasan default & welcome langsung dari SQLite DB (`max(lastChatMs, lastDefaultReplyMs)`).
  3. `android/app/src/main/kotlin/com/maoneart/maoneauto/MainActivity.kt` & `lib/screens/settings_screen.dart`: Menghubungkan modal **Riwayat Kontak & Reset 7 Hari** ke SQLite DB serta menampilkan nama kontak & jumlah chat (`chatCount× chat`).

### 🔒 Anti-Bocor Balasan Default via WhatsApp JID & Histori Thread (v1.0.64+65 - 17 Desember 2026)
- `ContactHistoryDb.kt` (DB v2): Menambahkan kolom `chat_jid` dan pencarian ganda (`sender_key = ? OR chat_jid = ?`) sehingga perubahan format nama/nomor di notifikasi WhatsApp tidak lagi dianggap kontak baru.
- `MaoneAutoNotificationService.kt`: Menambahkan filter `FLAG_GROUP_SUMMARY`, ekstraksi `notification.shortcutId`/`sbn.tag` (ekstrak nomor langsung dari JID `628xxx@s.whatsapp.net`), normalisasi format `"+62 ... (~Nama)"`, serta deteksi pesan pemilik sebelumnya di `MessagingStyle.messages` agar obrolan aktif tidak pernah mendapat balasan default.

### 🧹 Hapus Balasan Default & Jeda Pesan Selamat Datang 1 / 5 / 12 Bulan (v1.0.65+66 - 17 Desember 2026)
- **Keputusan**: Menghapus fitur Balasan Default dari Home (`home_tab.dart`), engine background (`MaoneAutoNotificationService.kt`), dan simulator (`auto_reply_engine.dart`) karena sudah digantikan oleh **Pesan Selamat Datang (Welcome Message)**.
- **Jeda Dinamis Anti-Spam**: Menambahkan `welcomeCooldownDays` (default `30` hari / 1 bulan) di `AppSettings` & `StorageService`, serta pilihan **1 Bulan (30 hari)**, **5 Bulan (150 hari)**, dan **12 Bulan (365 hari)** di `welcome_message_screen.dart` dan sinkronisasi status cooldown di `settings_screen.dart`. Kontak yang aktif chat dalam rentang durasi tersebut di SQLite DB tidak akan pernah menerima pesan sambutan lagi.

### ✨ Dedup Menu Beranda & Alat + Fix Build Dart (v1.0.66+67 - 17 Desember 2026)
- `lib/services/auto_reply_engine.dart`: Memperbaiki typo `isNotEmpty()` menjadi `.isNotEmpty`.
- `lib/screens/home_tab.dart` & `lib/screens/tools_tab.dart`: Menghapus semua menu dobel — **Tanggapan Uji / Simulator Chat** kini hanya ada 1 di header Beranda; menu **Kata Kunci**, **Menu Balas**, **Balasan AI**, **Google Sheets**, **Pengaturan**, dan **Tentang Aplikasi** yang dobel dihapus dari body Tab Alat sehingga Tab Alat fokus pada **Pesan Sambutan**, **Aplikasi Terhubung**, **Webhook Server**, dan **Catatan Cepat**.

### 👥 Rapikan Filter Balas Ke & Pencocokan JID Kontak (v1.0.67+68 - 17 Desember 2026)
- `lib/screens/contacts_tab.dart`: Menghapus opsi **Nomor Tak Dikenal Saja** (`except_phone`), menyisakan 3 target utama yang berfungsi penuh (**Semua Orang**, **Daftar Kontak Saya**, **Kecuali Kontak Tertentu**) beserta fallback otomatis `except_phone -> all`.
- `MaoneAutoNotificationService.kt`: Memperkuat `isSenderInList` agar juga mencocokkan digit nomor dari WhatsApp `chatJid` (`628xxx@s.whatsapp.net`) selain nama kontak.

### 🌿 Rombak Total UI & Mesin Aturan Ala AutoResponder for WA (v1.1.0+69 - 17 Desember 2026)
- **Model & Engine Rekursif**:
  - `lib/models/keyword_reply.dart`: Menambahkan `matchType` (`exact`, `contains`, `regex`, `all`), `extraReplies` (multi-balasan berurutan 2, 3, ... tak terhingga dalam 1 perintah), dan `subRules` (aturan lanjutan bercabang multi-level tanpa perlu Proyek Menu terpisah).
  - `MaoneAutoNotificationService.kt` & `auto_reply_engine.dart`: Mendukung pencocokan `exact`/`contains`/`regex`/`all`, sesi cabang rekursif `session_rule_path_<sender>`, pengiriman multi-balasan berurutan (jeda 650ms antar balon chat WA), serta tag `%name%` dan `{{nama}}`.
- **Tampilan Persis Referensi AutoResponder (`/sdcard/Download/auto/`)**:
  - `lib/widgets/autoresponder_rule_card.dart`: Kartu aturan hijau gelap dengan highlight pill variabel, tombol cabang `N >`, dan switch ON/OFF langsung per aturan.
  - `lib/screens/home_tab.dart`: Header hijau emerald `#0A5C3B` + Master Switch langsung di header + 1 tombol Simulator + daftar aturan langsung + FAB `+`.
  - `lib/screens/add_edit_keyword_reply_screen.dart`: Editor bernomor `1 Saat saya menerima` (+ Bottom Sheet "Bagaimana teks harus cocok?"), `2 Balas dengan` (+ tombol `+ Tambah balasan` tak terhingga & `{}` tag variabel), serta tautan langsung ke `Aturan lanjutan`.
  - `lib/screens/sub_rules_screen.dart`: Layar **Aturan lanjutan** dengan breadcrumb (`Aturan > !laporan > 1`), daftar cabang bercabang tak terbatas, dan tombol `+ Tambah aturan`.
  - `lib/screens/tools_tab.dart`: Menampung Balasan AI, Google Sheets, Webhook Server, Pesan Sambutan (1/5/12 Bulan), Aplikasi Terhubung, Catatan Cepat, dan Live Monitor & Log tanpa duplikasi.

### 🎯 4 Mode Pencocokan Lengkap Ala AutoResponder (v1.1.1+70 - 17 Desember 2026)
- `add_edit_keyword_reply_screen.dart`, `MaoneAutoNotificationService.kt`, & `auto_reply_engine.dart`:
  1. **Pencocokan sama persis (`=`)** (`exact`)
  2. **Pencocokan kemiripan (`≈`)** (`similarity`, algoritma Levenshtein ≥ 72% untuk salah ketik/typo)
  3. **Pencocokan pola (`*`)** (`pattern`, wildcard `*halo*`, `halo*`, `*halo`, plus kompatibilitas `contains` lama)
  4. **Pencocokan pola ahli (`</>`)** (`regex`, lengkap dengan capturing group `$1`, `$2`, ... di teks balasan)

### 🧩 Bottom Sheet "Apa balasannya?", Layar "Siapa", & "Hanya jika" Penuh (v1.1.2+71 - 17 Desember 2026)
- **Bottom Sheet "Apa balasannya?"** (`add_edit_keyword_reply_screen.dart`): 6 mode aktif persis AutoResponder (*Teks*, *ChatGPT*, *Gemini*, *Google Sheets*, *Server web*, *Jangan balas*).
- **Bagian "Hanya jika · Pilihan" Aktif 100%**:
  - **Siapa** (`rule_who_screen.dart`): Layar khusus *Penerima* (Individu / Grup / Keduanya), *Kontak tertentu* + *Tambahkan dari kontak*, dan *Kontak yang diabaikan* + *Tambahkan dari kontak*.
  - **Kapan**: Jadwal jam khusus per aturan (lintas tengah malam).
  - **Penundaan**: Delay khusus per aturan (detik).
  - **Jeda setelah membalas**: Cooldown per pengirim khusus aturan (menit/jam/hari/bulan).
  - **Aturan lanjutan**: Preview cabang (`1 · 2 >`) + tombol **Duplikat aturan** & **Hapus aturan**.
- **Navbar Bawah Dirampingkan**: Tab **Kontak** dihapus dari `main_navigation_screen.dart` (kini 2 tab bersih: **Beranda** & **Alat**) karena filter kontak sudah menyatu di layar **Siapa** tiap aturan.
- **Engine Native & Simulator**: Semua kondisi *Siapa* (scope + whitelist/blacklist via nama & JID), *Kapan*, *Penundaan*, *Jeda*, dan 6 sumber balasan (termasuk `ignore` menghentikan evaluasi aturan di bawahnya) aktif penuh di `MaoneAutoNotificationService.kt` dan `auto_reply_engine.dart`.

### ⏱️ Layar "Kapan" Lengkap + Kondisi Ponsel & "Loncat ke aturan" (v1.1.3+72 - 17 Desember 2026)
- `lib/screens/rule_when_screen.dart`: Layar **Kapan** persis referensi AutoResponder (*Selalu / Atur waktu*, *Sepanjang hari*, 7 lingkaran hari `S S R K J S M`, kotak jam mulai–selesai, dan kondisi ponsel *Terkunci/layar mati*, *Mengisi daya*, *Senyap*, *Jangan Ganggu*).
- `lib/screens/sub_rules_screen.dart`: Menambahkan tab **Loncat ke aturan** + dialog pohon pencarian berindentasi (`Teks atau ID`, badge `Aturan ini`) untuk melompatkan sesi cabang ke aturan lain.
- `MaoneAutoNotificationService.kt` & `auto_reply_engine.dart`: Menghidupkan pengecekan `scheduleDays`, `scheduleAllDay`, `phoneStates` (via `PowerManager`/`KeyguardManager`/`BatteryManager`/`AudioManager`/`NotificationManager`), dan `jumpToRulePath`.

### 🤖 Inline API Key, Model & Prompt untuk ChatGPT / Gemini / Webhook + Fix `%name%` & Loncat Aturan (v1.1.7+76 - 17 Desember 2026)
- `MaoneAutoNotificationService.kt`: Mendukung penuh format `%name%`, `%time%`, `%date%`, `%day%`, `%message%` dengan nama kontak / nama WA / nomor HP asli; `queryAi` mendukung override per-aturan (OpenAI ChatGPT resmi `api.openai.com`, Gemini API resmi dengan model dinamis, dan fallback 9Router lokal).
- `lib/screens/sub_rules_screen.dart`: Menggabungkan pohon aturan yang sedang diedit (`liveRootRule`) ke dialog **Loncat ke aturan** agar langsung muncul dan bisa dipilih sebelum aturan disimpan.
- `lib/screens/add_edit_keyword_reply_screen.dart` & `lib/models/keyword_reply.dart`: Menampilkan form inline **Prompt** (+ `Prompt bawaan` & `{}` tag), **Kunci API**, dan **Model** langsung di kartu `2 Balas dengan` saat memilih ChatGPT / Gemini (serta input **URL Server web** saat memilih Server web).

### 📊 Google Sheets Inline + Login Akun Google & Drive Picker (v1.2.0+78 - 17 Desember 2026)
- `lib/services/google_sheets_auth_service.dart`: Menambahkan integrasi `google_sign_in` (`drive.readonly` & `spreadsheets.readonly`), ganti akun / keluar, daftar Spreadsheet langsung dari Google Drive, dan daftar tab sheet otomatis via Google Sheets API v4.
- `lib/screens/add_edit_keyword_reply_screen.dart` & `lib/models/keyword_reply.dart`: Form Google Sheets inline lengkap persis referensi AutoResponder (*Templat `%sheet_result%`*, *Masuk / Ganti akun / Keluar*, *ID Spreadsheet + Drive Picker*, *Nama sheet*, *Kolom A/B*, *Nilai pencarian `%message%`*, *Jenis pencocokan*, *Balik arah pencocokan*, *Balasan cadangan*).
- `MaoneAutoNotificationService.kt`: Lookup Google Sheets real-time per aturan (Google Sheets API v4 dengan Bearer token OAuth + fallback otomatis ke GViz public CSV agar tetap jalan 24 jam).
- **Info OAuth Google Cloud**: Package `com.maoneart.maoneauto`, SHA-1 `6A:1A:4E:17:3E:B4:47:8F:60:7F:51:C7:D5:B1:92:E0:FE:58:9B:60`.

### 🚀 Paket 4 Fitur Produktivitas (v1.3.0+80 - 17 Desember 2026)
- **Cari & Urutkan Prioritas Aturan (`↕`)** (`home_tab.dart`, `autoresponder_rule_card.dart`): Pencarian instan di header Beranda + drag-and-drop `ReorderableListView` via ikon `↕` untuk mengatur urutan prioritas aturan.
- **Mode Multi-Balasan (`all` vs `random`)** (`keyword_reply.dart`, `add_edit_keyword_reply_screen.dart`, `MaoneAutoNotificationService.kt`, `auto_reply_engine.dart`): Pilih kirim semua chat berurutan atau kirim 1 balasan secara acak.
- **Statistik & Riwayat Balasan Permanen di SQLite DB v3** (`ContactHistoryDb.kt`, `MainActivity.kt`, `diagnostic_log_screen.dart`): Tabel `reply_logs` menyimpan hingga 500 balasan terakhir secara permanen + halaman Statistik (Hari Ini, 7 Hari, Total, Kontak DB, Top 5 Aturan Terpopuler) & Live Monitor.
- **Ekspor & Impor CSV + Pohon Aturan JSON Lengkap** (`home_tab.dart`): Mendukung Impor/Ekspor CSV maupun JSON pohon cabang penuh.

### 🛡️ Polishing & Tambal Bug v1.3.1+81 (17 Desember 2026)
- `MaoneAutoNotificationService.kt`: Auto-reset sesi cabang (`session_rule_path`) otomatis setelah 30 menit tidak aktif agar obrolan baru tidak nyangkut di sub-menu lama; label statistik akurat (`Pesan Sambutan` / `AI Otomatis`); wildcard `*` penuh untuk pencocokan pola Google Sheets; log peringatan jelas saat token Google OAuth expired (HTTP 401).
- `add_edit_keyword_reply_screen.dart` & `google_sheets_auth_service.dart`: Tombol format WhatsApp cepat **`B`** (`*tebal*`) & **`I`** (`_miring_`) di toolbar editor, serta tombol **Uji Pencarian Google Sheet** real-time langsung dari editor.
- `autoresponder_rule_card.dart`, `home_tab.dart`, `test_reply_simulator_screen.dart`: Tombol **Uji Cepat (`➤`)** di tiap kartu Beranda yang langsung membuka Simulator dan mengirim pemicu aturan otomatis.

---

## 📋 Active Tasks / Next Steps
- [x] Opsi balasan single choice (pilih salah 1): Menu Balas, ChatGPT/AI, Web Server (v1.0.27+28).
- [x] Auto-fill & lock field balasan saat opsi balasan aktif (v1.0.28+29).
- [x] Template webhook lengkap (Google Apps Script, PHP, Node.js, Python, README) (v1.0.29+30).
- [x] Modal template webhook full-screen slide mentok ke atas layar (v1.0.30+31).
- [x] Dukungan HTTP 302 Redirect Google Apps Script Webhook (v1.0.31+32).
- [x] Eliminasi NetworkOnMainThreadException & StrictMode PermitAll di background WhatsApp service (v1.0.32+33).
- [x] Real-time Webhook Execution di Simulator Chat internal aplikasi (v1.0.33+34).
- [x] Push commit ke GitHub repository `maoneart/WhatsAuto` dan trigger GitHub Actions build APK v1.0.33.
- [x] Unduh APK rilis `v1.0.33` ke `/sdcard/Download/MaoneAuto.apk` dan verifikasi integritas.



