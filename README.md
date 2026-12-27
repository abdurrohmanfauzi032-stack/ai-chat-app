# AI Chat App (FastAPI + PostgreSQL + Google Gemini + Flutter)

Aplikasi AI chat lintas platform (**Android Mobile** dan **Windows Desktop**) dengan penyimpanan riwayat percakapan (session) terpusat di database PostgreSQL.

## Arsitektur

```text
Flutter App (Android APK + Windows .exe)
        │  HTTPS + Bearer JWT (SSE Stream)
        ▼
FastAPI Backend ──► PostgreSQL (Neon / Supabase / Local)
        │  HTTPS + GEMINI_API_KEY (Stream)
        ▼
Google Gemini API
```

- Aplikasi klien tidak pernah memanggil Gemini secara langsung dan tidak menyimpan API key.
- Semua riwayat percakapan disimpan di PostgreSQL dengan isolasi per user (`user_id`).

## Struktur Folder

```text
ai-chat-app/
├── README.md
├── docs/
│   ├── architecture.md
│   └── api.md
├── backend/
│   ├── Dockerfile
│   ├── docker-compose.yml
│   ├── requirements.txt
│   ├── .env.example
│   └── app/
│       ├── main.py
│       ├── config.py
│       ├── database.py
│       ├── models.py
│       ├── schemas.py
│       ├── security.py
│       ├── services/
│       │   └── gemini.py
│       └── routers/
│           ├── auth.py
│           ├── conversations.py
│           └── messages.py
└── app/
    ├── pubspec.yaml
    └── lib/
        ├── main.dart
        ├── core/
        ├── models/
        ├── providers/
        ├── screens/
        └── widgets/
```

## Panduan Menjalankan Backend (Lokal)

1. Masuk ke folder `backend`:
   ```bash
   cd backend
   ```
2. Buat virtual environment & install dependensi:
   ```bash
   python -m venv .venv
   # Windows PowerShell:
   .venv\Scripts\Activate.ps1
   pip install -r requirements.txt
   ```
3. Salin `.env.example` menjadi `.env`, lalu isi:
   - `GEMINI_API_KEY` dari Google AI Studio
   - `DATABASE_URL` dari Neon / Supabase / PostgreSQL lokal (bisa juga `sqlite:///./dev.db` untuk uji coba lokal cepat)
   - `JWT_SECRET` string acak yang kuat
4. Jalankan server:
   ```bash
   uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
   ```
5. Buka dokumentasi Swagger UI di `http://localhost:8000/docs` dan cek health di `http://localhost:8000/health`.

## Menjalankan Backend dengan Docker

```bash
cd backend
docker build -t ai-chat-backend .
docker run --env-file .env -p 8000:8000 ai-chat-backend
```

Atau menggunakan Docker Compose (termasuk PostgreSQL lokal):

```bash
cd backend
docker compose up --build
```

## Panduan Menjalankan Aplikasi Flutter

1. Masuk ke folder `app`:
   ```bash
   cd app
   ```
2. Pastikan project platform (`android`, `windows`) sudah di-generate (bila belum ada):
   ```bash
   flutter create --platforms=android,windows .
   ```
3. Install dependensi:
   ```bash
   flutter pub get
   ```
4. Jalankan di Windows atau Android:
   ```bash
   flutter run -d windows
   flutter run -d android
   ```
5. Untuk APK release / Windows release:
   ```bash
   flutter build apk --release
   flutter build windows --release
   ```
6. Saat pertama kali dijalankan, Anda dapat mengatur **URL Backend** melalui tombol Pengaturan (default: `http://localhost:8000` di Windows atau `http://10.0.2.2:8000` di emulator Android).

> **Catatan Android Release:** Pastikan izin `android.permission.INTERNET` sudah tercantum di `app/android/app/src/main/AndroidManifest.xml`.
