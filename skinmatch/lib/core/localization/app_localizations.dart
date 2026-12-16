import 'package:flutter/material.dart';

class AppLocalizations {
  const AppLocalizations(this.locale);

  static const _fallback = AppLocalizations(Locale('id'));

  final Locale locale;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        _fallback;
  }

  String text(String source) {
    if (locale.languageCode != 'en') return source;
    final translated = _english[source];
    if (translated != null) return translated;
    final countMatch = RegExp(r'^(\d+) produk ditemukan$').firstMatch(source);
    if (countMatch != null) return '${countMatch.group(1)} products found';
    final questionProgressMatch = RegExp(r'^PERTANYAAN (\d+) DARI (\d+)$')
        .firstMatch(source);
    if (questionProgressMatch != null) {
      return 'QUESTION ${questionProgressMatch.group(1)} OF ${questionProgressMatch.group(2)}';
    }
    final containsMatch = RegExp(r'^Mengandung (.+)$').firstMatch(source);
    if (containsMatch != null) return 'Contains ${containsMatch.group(1)}';
    final withoutMatch = RegExp(r'^Tanpa (.+)$').firstMatch(source);
    if (withoutMatch != null) return 'Without ${withoutMatch.group(1)}';
    final ratingMatch = RegExp(r'^(\d+) bintang$').firstMatch(source);
    if (ratingMatch != null) return '${ratingMatch.group(1)} stars';
    final reviewRatingMatch = RegExp(r'^Beri nilai (\d+) bintang$')
        .firstMatch(source);
    if (reviewRatingMatch != null) {
      return 'Rate ${reviewRatingMatch.group(1)} stars';
    }
    final scannedAtMatch = RegExp(r'^Dipindai (.+)$').firstMatch(source);
    if (scannedAtMatch != null) return 'Scanned ${scannedAtMatch.group(1)}';
    final deleteReviewMatch = RegExp(
      r'^Ulasan untuk (.+) akan dihapus permanen\. Produk akan kembali berstatus Belum Direview\.$',
    ).firstMatch(source);
    if (deleteReviewMatch != null) {
      return 'The review for ${deleteReviewMatch.group(1)} will be permanently deleted. The product will return to Not Reviewed status.';
    }
    if (source.startsWith('Bahan: ')) {
      return source.replaceFirst('Bahan: ', 'Ingredients: ');
    }
    return source;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const Map<String, String> _english = {
    'Profil': 'Profile',
    'Edit Profil': 'Edit Profile',
    'Detail Profil': 'Profile Details',
    'Profil Kulit': 'Skin Profile',
    'Simpan & Terapkan': 'Save & Apply',
    'Simpan Perubahan': 'Save Changes',
    'Pilih tipe kulit terlebih dahulu': 'Please select your skin type first.',
    'Lengkapi Profil': 'Complete Your Profile',
    'Jenis Kelamin Biologis': 'Biological Sex',
    'Pilih rentang usia dan jenis kelamin terlebih dahulu.':
        'Select your age range and biological sex first.',
    'Lanjut ke Kuesioner': 'Continue to Questionnaire',
    'Demografi Klinis': 'Personal Details',
    'Nama Lengkap': 'Full Name',
    'ID Pengguna': 'User ID',
    'Masukkan nama lengkap': 'Enter your full name',
    'Nama lengkap tidak boleh kosong.': 'Full name cannot be empty.',
    'Rentang Usia': 'Age Range',
    'Profil Hormonal': 'Biological Sex',
    'Tipe Kulit Biologis': 'Skin Type',
    'Tipe Kulit': 'Skin Type',
    'Pilih satu tipe yang paling menggambarkan kondisi kulit Anda':
        'Choose the skin type that best describes your skin.',
    'Kuesioner Tipe Kulit': 'Skin Type Questionnaire',
    'Pilih manual': 'Choose manually',
    'Pilih satu jawaban yang paling sesuai.':
        'Choose the answer that best describes you.',
    'Lihat hasil': 'See results',
    'Tipe kulitmu': 'Your skin type',
    'Kecocokan jawabanmu': 'Your answer match',
    'Hasil ini perkiraan dari jawabanmu, bukan diagnosis medis.':
        'This is an estimate based on your answers, not a medical diagnosis.',
    'Simpan ke Profil': 'Save to Profile',
    'Ulangi Kuesioner': 'Retake Questionnaire',
    'Setelah cuci muka dan tanpa produk, 30 menit kemudian kulitmu terasa...': 'After washing your face and using no products, how does your skin feel after 30 minutes?',
    'Menjelang siang, bagaimana kondisi kulit wajahmu?':
        'How does your face feel by midday?',
    'Bagaimana kondisi kulit di area pipi?':
        'How does the skin on your cheeks feel?',
    'Bagaimana tampilan pori dan minyak di wajahmu?':
        'How visible are your pores, and how oily does your skin look?',
    'Bagaimana reaksi kulitmu saat mencoba produk baru?':
        'How does your skin react when trying a new product?',
    'Seberapa sering kulitmu terasa kencang atau bereaksi?':
        'How often does your skin feel tight or react?',
    'Nyaman, tidak kering dan tidak berminyak':
        'Comfortable, neither dry nor oily',
    'Kencang dan terasa kering': 'Tight and dry',
    'Mengilap dan berminyak': 'Shiny and oily',
    'Perih atau tampak kemerahan': 'Stinging or visibly red',
    'Terasa nyaman dan tidak terlalu mengilap':
        'Comfortable and not very shiny',
    'Terasa kering atau ada bagian yang mengelupas':
        'Feels dry or has flaky patches',
    'Mengilap, terutama di dahi, hidung, dan dagu':
        'Shiny, especially on the forehead, nose, and chin',
    'Mudah terasa gatal, perih, atau memerah':
        'Often feels itchy, stings, or gets red',
    'Terasa seimbang dan nyaman': 'Feels balanced and comfortable',
    'Sering terasa kasar, kencang, atau bersisik':
        'Often feels rough, tight, or flaky',
    'Sering tampak mengilap atau berminyak': 'Often looks shiny or oily',
    'Mudah memerah atau terasa tidak nyaman':
        'Easily becomes red or uncomfortable',
    'Pori tidak terlalu terlihat dan minyak seimbang':
        'Pores are not very visible and oil feels balanced',
    'Kulit terasa kering dan tampak kusam': 'Skin feels dry and looks dull',
    'Pori terlihat jelas dan wajah cepat berminyak':
        'Pores are visible and the face gets oily quickly',
    'Kulit mudah bereaksi dan tampak kemerahan':
        'Skin reacts easily and looks red',
    'Biasanya cocok, tidak ada keluhan': 'Usually fine, with no concerns',
    'Terasa lebih kering atau mengelupas': 'Feels drier or starts peeling',
    'Muncul jerawat atau komedo baru': 'New pimples or clogged pores appear',
    'Mudah merah, perih, atau gatal': 'Easily gets red, stings, or itches',
    'Jarang; kulit biasanya terasa nyaman':
        'Rarely; my skin usually feels comfortable',
    'Sering terasa kencang dan kurang lembap':
        'Often feels tight and lacking moisture',
    'Lebih sering berminyak daripada terasa kering': 'More often oily than dry',
    'Sering perih, gatal, atau kemerahan':
        'Often stings, itches, or becomes red',
    'AKTIVITAS': 'ACTIVITY',
    'PENGATURAN': 'SETTINGS',
    'Daftar produk yang Anda simpan': 'Your saved products',
    'Produk tersimpan': 'Saved Products',
    'Belum ada produk tersimpan': 'No saved products yet',
    'Simpan produk dari hasil analisis untuk melihatnya di sini.':
        'Save a product from its analysis to see it here.',
    'Produk tersimpan tidak dapat dimuat': 'Could not load saved products',
    'Produk berhasil disimpan.': 'Product saved.',
    'Produk dihapus dari simpanan.': 'Product removed from saved items.',
    'Menyimpan...': 'Saving...',
    'Merek belum tersedia': 'Brand unavailable',
    'Sesi Anda berakhir. Silakan masuk kembali.':
        'Your session has expired. Please sign in again.',
    'Profil tidak dapat dimuat': 'Could not load profile',
    'Tidak dapat memuat preferensi.': 'Could not load preferences.',
    'Profil kulit tidak dapat dimuat': 'Could not load your skin profile',
    'Ringkasan pindai tidak dapat dimuat': 'Could not load scan summary',
    'Tidak dapat keluar dari akun': 'Could not sign out',
    'Tidak dapat keluar dari akun. Coba lagi.':
        'Could not sign out. Please try again.',
    'Menu profil': 'Profile menu',
    'Halo': 'Hello',
    'Pengguna': 'User',
    'tahun': 'years',
    'Tipe kulit belum diatur': 'Skin type not set',
    'Profil Pengguna': 'User Profile',
    'Profil lengkap': 'Complete profile',
    'Belum ada hasil pindai': 'No scans yet',
    'Mulai pindai komposisi produk untuk melihat ringkasan di sini.':
        'Scan a product ingredient list to see your summary here.',
    'Mulai pindai': 'Start scanning',
    'Dipindai': 'Scanned',
    'Terakhir dipindai': 'Recently scanned',
    'Cari produk atau bahan...': 'Search products or ingredients...',
    'Hapus pencarian': 'Clear search',
    'Memuat filter': 'Loading filters',
    'Buka filter': 'Open filters',
    'Coba lagi': 'Try again',
    'Produk tidak ditemukan. Coba ubah kata kunci atau filter.':
        'No products found. Try changing your search or filters.',
    'Muat produk lainnya': 'Load more products',
    'Muat riwayat lainnya': 'Load more history',
    'Harga tidak tersedia': 'Price unavailable',
    'Analisis dengan ML': 'Analyze with ML',
    'Cari Produk Lain': 'Find Another Product',
    'Cari Produk': 'Find Products',
    'Kembali': 'Back',
    'Hapus': 'Delete',
    'Batal': 'Cancel',
    'Coba Lagi': 'Try Again',
    'Pindai Ulang': 'Scan Again',
    'Filter': 'Filters',
    'Mengandung bahan': 'Contains ingredients',
    'Tambah bahan yang dicari': 'Add ingredients to include',
    'Tanpa bahan': 'Excludes ingredients',
    'Tambah bahan yang dihindari': 'Add ingredients to exclude',
    'Tampilkan produk': 'Show products',
    'Pilih lebih dari satu': 'Select multiple',
    'Rentang harga': 'Price range',
    'Semua harga': 'Any price',
    'Di bawah Rp50rb': 'Under Rp50k',
    'Rp50–100rb': 'Rp50k–100k',
    'Rp100–150rb': 'Rp100k–150k',
    'Di atas Rp150rb': 'Over Rp150k',
    'Tambah bahan': 'Add ingredient',
    'Riwayat Pindai': 'Scan History',
    'Tidak ada produk ditemukan': 'No products found',
    'Ulasan berhasil disimpan.': 'Review saved.',
    'Ulasan berhasil dihapus.': 'Review deleted.',
    'Masalah': 'Issue',
    'Beri nilai': 'Rate',
    'Apa yang kamu rasakan?': 'How did it feel?',
    'Masalah apa yang muncul?': 'What issue did you experience?',
    'Jika reaksi berlanjut, hentikan pemakaian dan konsultasikan ke dokter kulit.': 'If the reaction continues, stop using the product and consult a dermatologist.',
    'Ceritakan pengalamanmu (opsional)': 'Describe your experience (optional)',
    'Ceritakan apa yang terjadi (opsional)':
        'Describe what happened (optional)',
    'Kirim Ulasan': 'Submit Review',
    'Hapus Ulasan': 'Delete Review',
    'Tutup form ulasan': 'Close review form',
    'Kirim': 'Submit',
    'Hapus ulasan ini?': 'Delete this review?',
    'Beri nilai ': 'Rate ',
    'bintang': 'stars',
    'Edit ulasan': 'Edit review',
    'AI Feedback Loop: Filter bahan pemicu telah diperketat untuk profil Anda':
        'AI feedback: ingredient filters have been refined for your profile.',
    'Bagaimana hasilnya di kulitmu?': 'How did it work for your skin?',
    'Patch Test': 'Patch Test',
    'Belum Direview': 'Not Reviewed',
    'Hasil analisis berdasarkan komposisi bahan yang terdeteksi.':
        'Analysis is based on the detected ingredients.',
    'Hasil model menunjukkan formula ini cocok dengan kulit':
        'The model indicates this formula may suit',
    'Hasil model menunjukkan formula ini kurang cocok dengan':
        'The model indicates this formula may not suit',
    'Komposisi Katalog': 'Catalog Ingredients',
    'INCI Terverifikasi': 'Verified INCI',
    'Semua bahan': 'All ingredients',
    'Pindai Lain': 'Scan Another',
    'Ketik Manual': 'Enter Manually',
    'Pindai Komposisi': 'Scan Ingredients',
    'Nama produk apa yang baru saja dipindai?':
        'What product did you just scan?',
    'Tambahkan nama agar mudah ditemukan di riwayat. Kamu juga bisa melewatinya.':
        'Add a name to find it easily in your history, or skip this step.',
    'Nama produk': 'Product name',
    'Nama produk wajib diisi.': 'Product name is required.',
    'Contoh: Hydrating Serum': 'Example: Hydrating Serum',
    'Lanjutkan Analisis': 'Continue Analysis',
    'Tips memindai': 'Scanning tips',
    'Terjadi kesalahan.': 'Something went wrong.',
    'Tidak dapat membuka galeri.': 'Could not open gallery.',
    'Matikan flash': 'Turn off flash',
    'Nyalakan flash': 'Turn on flash',
    'Kamera perlu izin': 'Camera permission required',
    'Profil kulitmu': 'Your skin profile',
    'Selamat Datang': 'Welcome',
    'Buat Akun Baru': 'Create a New Account',
    'Masuk untuk melanjutkan analisis skincare Anda.':
        'Sign in to continue your skincare analysis.',
    'Lengkapi data berikut untuk mulai menggunakan SkinMatch.':
        'Complete the following details to start using SkinMatch.',
    'Belum punya akun? ': 'Don’t have an account? ',
    'Sudah punya akun? ': 'Already have an account? ',
    'Daftar Disini': 'Sign Up',
    'Ketentuan Layanan': 'Terms of Service',
    'Kebijakan Privasi Data Medis Kulit': 'Skin Health Data Privacy Policy',
    ' kami.': '.',
    'Dengan masuk atau mendaftar, Anda menyetujui ':
        'By signing in or registering, you agree to the ',
    ' & ': ' and ',
    'Kenali skincare yang cocok untuk kulitmu':
        'Discover skincare that suits your skin',
    'Pindai komposisi produk, lalu temukan kecocokannya dengan profil kulitmu.':
        'Scan product ingredients and see how they match your skin profile.',
    'Lihat Tutorial': 'View Tutorial',
    'Isi profil kulitmu': 'Set up your skin profile',
    'Pilih tipe kulit dan bahan yang ingin dihindari. Hasil scan akan disesuaikan dengan profilmu.': 'Choose your skin type and ingredients to avoid. Scan results will be tailored to your profile.',
    'Pindai daftar bahan': 'Scan the ingredient list',
    'Arahkan kamera ke label komposisi (INCI). Pastikan teks terlihat jelas atau pilih foto dari galeri.': 'Point the camera at the ingredient label (INCI). Make sure the text is clear or choose a photo from your gallery.',
    'Baca hasilnya': 'Review the results',
    'Lihat apakah produk Cocok atau Tidak Cocok, serta bahan kunci dan bahan yang perlu diwaspadai. Simpan produk ke riwayat untuk membandingkannya nanti.': 'See whether a product is suitable, and review key ingredients and cautions. Save scans to compare them later.',
    'Tutup tutorial': 'Close tutorial',
    'Lanjut': 'Next',
    'Lupa Kata Sandi?': 'Forgot Password?',
    'Fitur reset kata sandi belum tersedia di server.':
        'Password reset is not available on the server yet.',
    'Masukkan email yang terdaftar untuk mengatur ulang kata sandi Anda.':
        'Enter your registered email to reset your password.',
    'Kirim Tautan Reset': 'Send Reset Link',
    'Kembali ke Masuk': 'Back to Sign In',
    'Nama Lengkap *': 'Full Name *',
    'Nama sesuai identitas Anda': 'Name as shown on your ID',
    'Email *': 'Email *',
    'Kata Sandi *': 'Password *',
    'Minimal 8 karakter & kombinasi unik':
        'At least 8 characters with a unique combination',
    'Konfirmasi Kata Sandi *': 'Confirm Password *',
    'Ketik ulang kata sandi': 'Re-enter your password',
    'Konfirmasi kata sandi wajib diisi': 'Please confirm your password',
    'Kata sandi tidak sama': 'Passwords do not match',
    'Daftar Akun': 'Create Account',
    'Lemah': 'Weak',
    'Sedang': 'Fair',
    'Baik': 'Good',
    'Kuat': 'Strong',
    'Saya menyetujui ': 'I agree to the ',
    ' SkinMatch.': ' SkinMatch.',
    'Anda harus menyetujui terlebih dahulu':
        'You must agree to the terms first.',
    'Ingat saya': 'Remember me',
    'Kata sandi': 'Password',
    'DERMATOLOGIST VERIFIED AI': 'DERMATOLOGIST-VERIFIED AI',
    'Personalisasi Analisis Keamanan Skincare\nBerbasis AI & OCR':
        'Personalized Skincare Safety Analysis\nPowered by AI & OCR',
    'Riwayat & Ulasan': 'Scan History & Reviews',
    'Lihat produk yang dipindai': 'View your scanned products',
    'produk dipindai': 'products scanned',
    'Disimpan': 'Saved',
    'Akun': 'Account',
    'Email akun dan profil kulit': 'Account email and skin profile',
    'Preferensi': 'Preferences',
    'Bahasa dan tema': 'Language and theme',
    'Pengaturan bahasa dan tema belum tersedia.':
        'Language and theme settings are not available yet.',
    'Privasi & Data': 'Privacy & Data',
    'Pengelolaan privasi dan data': 'Privacy and data management',
    'Kebijakan & Data': 'POLICY & DATA',
    'Kebijakan privasi': 'Privacy policy',
    'Cara kami mengelola datamu': 'How we handle your data',
    'SkinMatch menyimpan data profil kulit, riwayat pemindaian, ulasan, dan produk tersimpan pada akun Anda. Anda dapat menghapus riwayat scan yang tidak disimpan atau menghapus akun beserta seluruh datanya melalui halaman ini.': 'SkinMatch stores your skin profile, scan history, reviews, and saved products with your account. You can delete unsaved scan history or delete your account and all its data from this page.',
    'Hapus riwayat scan': 'Delete scan history',
    'Hapus riwayat scan?': 'Delete scan history?',
    'Riwayat scan yang tidak disimpan akan dihapus permanen beserta ulasannya. Produk tersimpan dan analisis katalog akan tetap ada.': 'Unsaved scan history and its reviews will be permanently deleted. Saved products and catalog analyses will remain.',
    'Hapus riwayat': 'Delete history',
    'Riwayat berhasil dihapus': 'History deleted',
    'scan dihapus': 'scans deleted',
    'produk tersimpan dipertahankan': 'saved products retained',
    'Riwayat dihapus, tetapi sebagian gambar gagal dibersihkan. Hubungi dukungan.': 'History was deleted, but some images could not be removed. Contact support.',
    'Memuat riwayat scan...': 'Loading scan history...',
    'Riwayat scan tidak dapat dimuat': 'Could not load scan history',
    'Zona berbahaya': 'DANGER ZONE',
    'Hapus akun': 'Delete account',
    'Hapus akun secara permanen?': 'Permanently delete account?',
    'Akun, profil, semua riwayat scan, ulasan, dan produk tersimpan akan dihapus. Tindakan ini tidak dapat dibatalkan. Masukkan kata sandi untuk melanjutkan.': 'Your account, profile, all scan history, reviews, and saved products will be deleted. This cannot be undone. Enter your password to continue.',
    'Hapus permanen akun, profil, riwayat, ulasan, dan produk tersimpan.': 'Permanently delete your account, profile, history, reviews, and saved products.',
    'Menghapus akun...': 'Deleting account...',
    'Hapus Akun Saya': 'Delete My Account',
    'Akun dan semua data berhasil dihapus.':
        'Account and all data deleted successfully.',
    'Akun dihapus, tetapi sebagian gambar gagal dibersihkan. Hubungi dukungan.': 'Account was deleted, but some images could not be removed. Contact support.',
    'Tidak dapat mengakses penyimpanan aman.':
        'Could not access secure storage.',
    'Profil kulit dan riwayat pemindaian ditautkan ke akun untuk mendukung analisis dan akses riwayat.': 'Your skin profile and scan history are linked to your account to support analysis and let you access your history.',
    'Bantuan & Tentang': 'Help & About',
    'Bantuan, panduan, dan informasi aplikasi':
        'Help, guides, and app information',
    'Bantuan': 'HELP',
    'Tentang': 'ABOUT',
    'Cara kerja skor': 'How the score works',
    'Bagaimana kecocokan dihitung': 'How suitability is calculated',
    'Model menilai formula produk berdasarkan tipe kulit pada profil Anda. Skor model dibandingkan dengan batas penilaian untuk menentukan hasil Cocok atau Tidak Cocok. Skor bukan diagnosis medis atau jaminan keamanan. Produk katalog dinilai sebagai formula secara keseluruhan, bukan penilaian keamanan setiap bahan secara terpisah.': 'The model evaluates the product formula using the skin type in your profile. Its score is compared with a threshold to determine whether the product is Suitable or Not Suitable. The score is not a medical diagnosis or a safety guarantee. Catalog products are evaluated as a formula, not for the safety of each ingredient individually.',
    'FAQ': 'FAQ',
    'Pertanyaan yang sering diajukan': 'Frequently asked questions',
    'Tutorial penggunaan': 'How to use',
    'Lihat lagi panduan 3 langkah': 'Review the 3-step guide',
    '1. Lengkapi profil kulit dan bahan yang ingin dihindari.':
        '1. Complete your skin profile and list ingredients to avoid.',
    '2. Pindai label INCI dengan jelas atau pilih foto dari galeri.':
        '2. Scan a clear INCI label or choose a photo from your gallery.',
    '3. Tinjau hasil kecocokan, bahan, dan peringatannya.':
        '3. Review the suitability result, ingredients, and warnings.',
    'Syarat & ketentuan': 'Terms & conditions',
    'Harap baca ketentuan penting berikut sebelum menggunakan SkinMatch.':
        'Please read these important terms before using SkinMatch.',
    '1. Penggunaan layanan': '1. Use of the service',
    'SkinMatch memberikan panduan kecocokan produk berdasarkan komposisi yang tersedia dan profil kulit Anda. Dengan menggunakan aplikasi, Anda setuju menggunakan informasi ini sebagai panduan, bukan sebagai satu-satunya dasar keputusan.': 'SkinMatch provides product suitability guidance based on available ingredient information and your skin profile. By using the app, you agree to use this information as guidance, not as the sole basis for a decision.',
    '2. Bukan saran medis': '2. Not medical advice',
    'Hasil analisis bukan diagnosis, resep, atau jaminan keamanan produk. SkinMatch tidak menggantikan pemeriksaan maupun saran dokter atau tenaga kesehatan.': 'Analysis results are not a diagnosis, prescription, or guarantee of product safety. SkinMatch does not replace an examination or advice from a doctor or healthcare professional.',
    '3. Akurasi informasi': '3. Information accuracy',
    'Hasil dapat tidak lengkap atau keliru karena kualitas foto, pembacaan teks, data katalog, atau keterbatasan model. Periksa kembali daftar bahan pada kemasan produk.': 'Results may be incomplete or incorrect due to photo quality, text recognition, catalog data, or model limitations. Always check the ingredient list on the product packaging.',
    '4. Profil dan akun': '4. Profile and account',
    'Anda bertanggung jawab menjaga keamanan akun dan memastikan informasi profil kulit yang diberikan tetap akurat. Pengelolaan data dijelaskan pada halaman Privasi & Data.': 'You are responsible for keeping your account secure and ensuring your skin profile information is accurate. Data handling is described on the Privacy & Data page.',
    '5. Keputusan penggunaan produk': '5. Product-use decisions',
    'Keputusan untuk membeli atau menggunakan produk tetap berada pada Anda. Lakukan uji tempel bila diperlukan, hentikan penggunaan jika timbul reaksi, dan konsultasikan masalah serius kepada dokter kulit.': 'You are responsible for deciding whether to buy or use a product. Patch test when appropriate, stop use if a reaction occurs, and consult a dermatologist about serious concerns.',
    '6. Ketersediaan layanan': '6. Service availability',
    'Fitur dan layanan dapat berubah atau tidak tersedia sementara. SkinMatch tidak menjamin hasil analisis selalu tersedia atau sesuai untuk setiap kondisi kulit.': 'Features and services may change or be temporarily unavailable. SkinMatch does not guarantee that analysis results will always be available or suitable for every skin condition.',
    'Versi aplikasi': 'App version',
    'Catatan penting': 'Important note',
    'SkinMatch memberi panduan berdasarkan komposisi produk, bukan diagnosis medis. Untuk masalah kulit yang berat atau alergi, konsultasikan ke dokter kulit.': 'SkinMatch provides guidance based on product ingredients, not a medical diagnosis. Consult a dermatologist about serious skin concerns or allergies.',
    'Apakah hasil analisis merupakan diagnosis medis?':
        'Is the analysis a medical diagnosis?',
    'Tidak. Hasil hanya panduan kecocokan komposisi dan tidak menggantikan konsultasi dokter kulit.': 'No. The result is only ingredient suitability guidance and does not replace a dermatologist consultation.',
    'Mengapa hasilnya mengikuti tipe kulit saya?':
        'Why does the result depend on my skin type?',
    'Tipe kulit yang tersimpan di profil digunakan sebagai acuan model saat menilai kecocokan formula.': 'The skin type saved in your profile is used by the model when evaluating formula suitability.',
    'Apakah produk katalog dinilai per bahan?':
        'Are catalog products evaluated ingredient by ingredient?',
    'Tidak. Produk katalog dinilai berdasarkan formula secara keseluruhan, bukan keamanan setiap bahan secara terpisah.': 'No. Catalog products are evaluated as a whole formula, not for the safety of each ingredient individually.',
    'Bagaimana agar hasil pindai lebih akurat?':
        'How can I get a more accurate scan?',
    'Pastikan tulisan daftar bahan terlihat jelas, tidak terlipat, dan mendapat pencahayaan yang cukup.':
        'Make sure the ingredient list is clear, not folded, and well lit.',
    'Konfirmasi keluar': 'Confirm sign out',
    'Apakah Anda yakin ingin keluar dari akun ini?':
        'Are you sure you want to sign out of this account?',
    'Keluar': 'Sign Out',
    'SkinMatch v1.0.0': 'SkinMatch v1.0.0',
    'Pengguna SkinMatch': 'SkinMatch User',
    'Tutup': 'Close',
    'Indonesia': 'Indonesia',
    'Bahasa Indonesia': 'Indonesian',
    'English': 'English',
    'English (US)': 'English (US)',
    'Tema': 'Theme',
    'Terang': 'Light',
    'Latar krem, teks gelap': 'Cream background, dark text',
    'Gelap': 'Dark',
    'Nyaman untuk malam hari': 'Comfortable at night',
    'Ikuti sistem': 'Follow system',
    'Sesuai pengaturan perangkat': 'Use device settings',
    'Perubahan langsung diterapkan, tanpa tombol simpan.':
        'Changes apply immediately. No save button needed.',
    'BAHASA': 'LANGUAGE',
    'TEMA': 'THEME',
    'Tidak dapat menyimpan preferensi.': 'Could not save your preference.',
    'Normal': 'Normal',
    'Kering': 'Dry',
    'Berminyak': 'Oily',
    'Sensitif': 'Sensitive',
    'Female': 'Female',
    'Male': 'Male',
    'Wanita': 'Female',
    'Pria': 'Male',
    'Kulit': 'Skin',
    'Beranda': 'Home',
    'Cari': 'Search',
    'Pindai': 'Scan',
    'Riwayat': 'History',
    'Hai, ': 'Hello, ',
    'Selamat pagi': 'Good morning',
    'Selamat siang': 'Good afternoon',
    'Selamat sore': 'Good afternoon',
    'Selamat malam': 'Good evening',
    'Cek komposisi skincare-mu sekarang': 'Check your skincare ingredients',
    'Pindai label komposisi dan lihat kecocokannya dengan kulitmu.':
        'Scan an ingredient label and see how it matches your skin.',
    'Lihat semua': 'See all',
    'Lengkapi profil kulitmu': 'Complete your skin profile',
    'Ubah': 'Edit',
    'Memuat...': 'Loading...',
    'Tidak ada data': 'No data available',
    'Pindai produk pertamamu': 'Scan your first product',
    'Cari produk': 'Search products',
    'Produk tidak ditemukan': 'No products found',
    'Semua': 'All',
    'Nama': 'Name',
    'Merek': 'Brand',
    'Bahan': 'Ingredient',
    'Harga terendah': 'Lowest price',
    'Harga tertinggi': 'Highest price',
    'Harga': 'Price',
    'Kategori': 'Category',
    'Merek produk': 'Product brands',
    'Urutkan': 'Sort by',
    'Reset': 'Reset',
    'Terapkan': 'Apply',
    'Pindai INCI': 'Scan INCI',
    'Galeri': 'Gallery',
    'Pastikan pencahayaan cukup dan teks kemasan tidak terlipat.':
        'Use good lighting and make sure the label is not folded.',
    'Pastikan pencahayaan cukup dan teks kemasan tidak terlipat agar OCR maksimal.': 'Use good lighting and make sure the label is not folded for better OCR.',
    'Menyiapkan kamera...': 'Preparing camera...',
    'Izin kamera diperlukan': 'Camera permission required',
    'Izin kamera ditolak': 'Camera permission denied',
    'Kamera tidak tersedia': 'Camera unavailable',
    'Kamera gagal dibuka': 'Could not open camera',
    'Izinkan akses kamera untuk memindai label. Anda tetap bisa memilih foto dari galeri.': 'Allow camera access to scan labels. You can still choose a photo from your gallery.',
    'Aktifkan izin kamera melalui Pengaturan aplikasi, atau pilih foto dari galeri.': 'Enable camera permission in app settings, or choose a photo from your gallery.',
    'Perangkat ini tidak dapat membuka kamera. Silakan pilih foto dari galeri.': 'This device cannot open the camera. Please choose a photo from your gallery.',
    'Terjadi kesalahan saat membuka kamera.':
        'An error occurred while opening the camera.',
    'Buka Pengaturan': 'Open Settings',
    'Arahkan kamera ke daftar komposisi (INCI)':
        'Point the camera at the ingredients list (INCI)',
    'Mengambil foto...': 'Capturing photo...',
    'Tahan perangkat tetap stabil': 'Hold your device steady',
    'Mengoptimalkan gambar...': 'Optimizing image...',
    'Menyiapkan foto untuk analisis': 'Preparing photo for analysis',
    'Menganalisis INCI List...': 'Analyzing ingredient list...',
    'AI Vision OCR sedang bekerja': 'AI vision OCR is processing',
    'Memproses...': 'Processing...',
    'Mohon tunggu': 'Please wait',
    'Input komposisi manual segera hadir.':
        'Manual ingredient entry is coming soon.',
    'Hasil Analisis': 'Analysis Result',
    'Komposisi INCI': 'INCI Ingredients',
    'Kunci': 'Key',
    'Perhatian': 'Caution',
    'BELUM DIKETAHUI': 'UNKNOWN',
    'Informasi tentang bahan ini belum cukup untuk menilai pengaruhnya pada kulit. '
            'Artinya, sistem belum dapat menyimpulkan apakah bahan ini aman atau berisiko.':
        'There is not enough information to assess this ingredient’s effect on skin. The system cannot determine whether it is safe or risky.',
    'Komposisi bahan kurang selaras dengan tipe kulit Anda.':
        'The ingredient formula may not align with your skin type.',
    'Simpan': 'Save',
    'Tersimpan': 'Saved',
    'Email atau kata sandi salah': 'Incorrect email or password',
    'Masuk': 'Sign In',
    'Daftar': 'Sign Up',
    'Email': 'Email',
    'Kata Sandi': 'Password',
    'Belum punya akun?': 'Don’t have an account?',
    'Sudah punya akun?': 'Already have an account?',
    'Konfirmasi Kata Sandi': 'Confirm Password',
    'Buat Akun': 'Create Account',
    'Mulai Sekarang': 'Get Started',
    'Selamat datang di SkinMatch': 'Welcome to SkinMatch',
    'Analisis skincare yang lebih personal':
        'More personalized skincare analysis',
    'Selesai': 'Done',
    'Tidak Cocok': 'Not Suitable',
    'Perlu Perhatian': 'Needs Attention',
    'Cocok': 'Suitable',
    'LANGKAH': 'STEP',
    'DARI': 'OF',
    'Barrier Rusak': 'Damaged Skin Barrier',
    'Rentan Jerawat': 'Acne-Prone',
    'Eksim': 'Eczema',
    'Rosacea': 'Rosacea',
    'Hiperpigmentasi': 'Hyperpigmentation',
    'Tekstur Kasar': 'Rough Texture',
    'Izin kamera diperlukan untuk memindai label.':
        'Camera access is required to scan a label.',
    'Izin kamera ditolak. Aktifkan lewat Pengaturan aplikasi.':
        'Camera permission was denied. Enable it in app settings.',
    'Kamera tidak tersedia di perangkat ini.':
        'The camera is unavailable on this device.',
    'Flash tidak tersedia di perangkat ini.':
        'The flash is unavailable on this device.',
    'Gagal mengambil foto. Silakan coba lagi.':
        'Could not capture the photo. Please try again.',
    'Gagal memproses gambar. Silakan coba lagi.':
        'Could not process the image. Please try again.',
    'Ukuran gambar terlalu besar. Silakan ambil ulang foto.':
        'The image is too large. Please take another photo.',
    'Gagal menganalisis gambar. Silakan coba lagi.':
        'Could not analyze the image. Please try again.',
    'Terjadi kesalahan. Silakan coba lagi.':
        'Something went wrong. Please try again.',
    'File sumber tidak ditemukan': 'Source file was not found',
    'Server tidak mengembalikan ID pindai yang valid.':
        'The server did not return a valid scan ID.',
    'Route tidak ditemukan': 'Route not found',
    'HERO': 'HERO',
    'AMAN': 'SAFE',
    'PERHATIAN': 'CAUTION',
    'IRITAN': 'IRRITANT',
    'Terasa nyaman, tidak terlalu kering atau berminyak.':
        'Feels comfortable—not too dry or oily.',
    'Sering terasa kering atau tertarik, kadang tampak bersisik.':
        'Often feels dry or tight and may look flaky.',
    'Wajah cepat mengilap, terutama di dahi, hidung, dan dagu.':
        'Gets shiny quickly, especially on the forehead, nose, and chin.',
    'Mudah merah, gatal, atau perih saat terkena produk tertentu.':
        'Easily gets red, itchy, or stings when using certain products.',
    'Email wajib diisi': 'Email is required',
    'Format email tidak valid': 'Invalid email format',
    'Email atau No. Handphone wajib diisi': 'Email or phone number is required',
    'Format No. Handphone tidak valid': 'Invalid phone number format',
    'Kata sandi wajib diisi': 'Password is required',
    'Minimal 8 karakter': 'At least 8 characters',
    'Nama lengkap wajib diisi': 'Full name is required',
  };
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'id' || locale.languageCode == 'en';

  @override
  Future<AppLocalizations> load(Locale locale) async {
    return AppLocalizations(locale);
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

extension AppLocalizationsContext on BuildContext {
  String tr(String source) => AppLocalizations.of(this).text(source);
}
