# Laporan Evaluasi OCR & Ekstraksi Komposisi (Gold Standard)

Dokumen ini mencatat hasil evaluasi pengenalan teks (OCR) dan ekstraksi daftar bahan (*ingredients list*) pada foto kemasan nyata (*gold standard*) proyek SkinMatch.

## 1. Ringkasan Metrik Utama

Berdasarkan evaluasi end-to-end pada **29 produk / 46 foto** (setelah mengecualikan 3 produk yang ditahan karena ketidakpastian bacaan):

| Metrik | Nilai | Keterangan / Ambang Batas Gate (§9.1) |
|---|---|---|
| **CER Median (Keseluruhan)** | **0,111** | Karakter salah terhadap total acuan (46 foto) |
| **CER Median (Blok Ditemukan)** | **0,094** | Subset valid dengan penanda blok bahan (n = 40) |
| **Precision Ekstraksi (Pooled)** | **0,884** | Lulus (Target ≥ 0,85) |
| **Recall Ekstraksi (Pooled)** | **0,792** | Belum Lulus (Target ≥ 0,80) |
| **Micro-F1 Ekstraksi** | **0,836** | Harmonic mean precision & recall |

---

## 2. Rincian Per Kondisi Foto

Pengujian dilakukan secara berpasangan pada produk yang sama untuk mengisolasi efek kondisi pengambilan gambar:

| Kondisi | Jumlah (n) | CER Median | WER Median | Precision | Recall | Status / Grade |
|---|---|---|---|---|---|---|
| **`jelas` (Acuan)** | 10 | 0,065 | 0,059 | 0,952 | 0,918 | Terbatas |
| **`redup`** | 10 | 0,154 | 0,291 | 0,892 | 0,811 | Terbatas |
| **`miring`** | 4 | 0,195 | 0,487 | 0,914 | 0,711 | Terbatas |
| **`melengkung`** | 9 | 0,150 | 0,218 | 0,866 | 0,642 | Terbatas |
| **`glare` (Pantulan)** | 13 | 0,115 | 0,317 | 0,842 | 0,832 | Terbatas |

---

## 3. Selisih Berpasangan Terhadap Kondisi Jelas

Membandingkan produk yang sama pada kondisi tidak ideal terhadap kondisi `jelas`:
- **`redup`**: +0,064 (n = 3)
- **`glare`**: +0,157 (n = 4)
- **`miring`**: +0,371 (n = 2)
- **`melengkung`**: +0,729 (n = 1)

*Catatan: Arah konsisten (semua kondisi lebih buruk dari `jelas`), namun jumlah pasangan langsung terlalu kecil untuk simpulan mutlak per kondisi.*

---

## 4. Status Gate Evaluasi (§9.1)

1. **CER Kondisi Sulit (< 0,25)**: **0,115 → LULUS**
2. **CER Kondisi Jelas (< 0,05)**: **0,065 → BELUM LULUS**
3. **Precision Ekstraksi (≥ 0,85)**: **0,884 → LULUS**
4. **Recall Ekstraksi (≥ 0,80)**: **0,792 → BELUM LULUS**

---

## 5. Lokasi Artefak Lengkap

Seluruh data mentah, skrip evaluasi, lexicon, dan berkas anotasi per produk dapat diakses pada direktori:
`MachineLearning/eval_ocr/`
