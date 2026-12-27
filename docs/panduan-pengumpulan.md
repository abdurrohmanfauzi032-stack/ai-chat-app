# Panduan Pengumpulan & Demo UAS (Soal Kelas A)

Checklist langkah demi langkah agar proyek **AI Chat App (FastAPI + PostgreSQL + Google Gemini + Flutter)** siap disetor dan didemokan.

---

## 1. Persiapan Layanan Gratis (Tanpa Kartu Kredit)

1. **Google Gemini API Key**
   - Buka https://aistudio.google.com/
   - Buat API Key baru → salin nilainya untuk `GEMINI_API_KEY`.
2. **PostgreSQL Online (Neon atau Supabase)**
   - Buat database PostgreSQL baru (free tier).
   - Salin connection string (`postgresql://USER:PASSWORD@HOST/DBNAME?sslmode=require`) untuk `DATABASE_URL`.
3. **JWT Secret**
   - Buat string acak panjang (minimal 32 karakter), misalnya di PowerShell:
     ```powershell
     python -c "import secrets; print(secrets.token_urlsafe(48))"
     ```

---

## 2. Konfigurasi & Uji Backend Lokal

1. Salin `backend/.env.example` menjadi `backend/.env`.
2. Isi `DATABASE_URL`, `JWT_SECRET`, dan `GEMINI_API_KEY`.
3. Jalankan backend:
   ```powershell
   cd backend
   .\.venv\Scripts\Activate.ps1
   uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
   ```
4. Verifikasi:
   - Buka `http://localhost:8000/health` → harus mengembalikan `{"status": "ok", ...}`.
   - Buka `http://localhost:8000/docs` → uji `POST /auth/register`, `POST /auth/login`, dan `POST /conversations`.

---

## 3. Deploy Backend Online (HTTPS)

Gunakan `backend/Dockerfile` di platform hosting Docker (misalnya EthioDeploy / Render / Railway / VPS Ubuntu):
- Set Environment Variables di dashboard hosting:
  - `DATABASE_URL`
  - `JWT_SECRET`
  - `GEMINI_API_KEY`
  - `GEMINI_MODEL=gemini-3.5-flash-lite`
  - `CORS_ORIGINS=*`
- Setelah deploy selesai, uji:
  - `https://<domain-backend-anda>/health`
  - `https://<domain-backend-anda>/docs`

---

## 4. Build Aplikasi Flutter (Android APK & Windows `.exe`)

Karena workflow GitHub Actions sudah disiapkan di `.github/workflows/flutter-build.yml`:
1. Buat repository GitHub baru (jangan commit `backend/.env` — sudah di-ignore oleh `.gitignore`).
2. Push folder proyek ini ke branch `main`:
   ```powershell
   git init
   git add .
   git commit -m "Initial commit: AI Chat App"
   git branch -M main
   git remote add origin https://github.com/<username>/<repo>.git
   git push -u origin main
   ```
3. Buka tab **Actions** di GitHub → tunggu workflow **Build Flutter Apps (Android APK & Windows)** selesai (hijau).
4. Unduh kedua artifact:
   - `ai-chat-android-apk` → install di HP Android.
   - `ai-chat-windows-release` → ekstrak dan jalankan `.exe` di Windows.

> **Tips:** Sebelum build final, Anda juga dapat mengganti `defaultBackendUrl` di `app/lib/core/config.dart` langsung ke URL HTTPS backend yang sudah aktif, atau memasukkannya lewat menu **Pengaturan Server** di dalam aplikasi.

---

## 5. Skenario Demo Saat Penilaian / Presentasi

1. **Tunjukkan Server Online:** buka `https://<domain-backend>/health` dan `/docs`.
2. **Registrasi & Login:** buat akun di aplikasi **Windows**, lalu login.
3. **Kirim Pertanyaan ke AI:** tunjukkan jawaban streaming (SSE) muncul bertahap + judul percakapan terisi otomatis.
4. **Simpan & Muat Ulang Session (Bukti Database):**
   - Tutup aplikasi Windows atau buka **Android** dengan akun yang sama.
   - Tunjukkan riwayat percakapan **muncul kembali** dari PostgreSQL dan percakapan bisa dilanjutkan.
5. **Isolasi Pengguna:** login dengan akun kedua dan tunjukkan percakapan akun pertama tidak terlihat.
6. **Manajemen Session:** tunjukkan fitur ganti judul dan hapus percakapan.
