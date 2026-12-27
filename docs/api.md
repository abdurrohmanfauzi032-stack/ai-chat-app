# Dokumentasi API

Base URL produksi: `https://ai-chat-app.ethiodeploy.app`  
Base URL lokal: `http://localhost:8000`

## Daftar Endpoint

| Method | Endpoint | Auth | Fungsi |
| --- | --- | --- | --- |
| `GET` | `/` | Tidak | Status server & tautan docs/health |
| `GET` | `/health` | Tidak | Cek status server |
| `POST` | `/auth/register` | Tidak | Registrasi akun baru |
| `POST` | `/auth/login` | Tidak | Login & kembalikan JWT |
| `GET` | `/auth/me` | JWT | Ambil profil user aktif |
| `GET` | `/conversations` | JWT | Daftar sesi milik user (`updated_at DESC`) |
| `POST` | `/conversations` | JWT | Buat sesi baru |
| `GET` | `/conversations/{id}` | JWT | Detail sesi + riwayat pesan |
| `PATCH` | `/conversations/{id}` | JWT | Ganti judul sesi |
| `DELETE` | `/conversations/{id}` | JWT | Hapus sesi beserta pesannya |
| `POST` | `/conversations/{id}/stream` | JWT + Rate Limit | Kirim pertanyaan & stream jawaban SSE |

## Format Event SSE (`POST /conversations/{id}/stream`)

Request body:
```json
{
  "content": "Jelaskan apa itu FastAPI secara singkat"
}
```

Response (`Content-Type: text/event-stream`):

1. `event: user_saved`
   ```json
   {"message_id": "...", "conversation_id": "...", "title": "Jelaskan apa itu FastAPI secara singkat", "created_at": "..."}
   ```
2. `event: status`
   ```json
   {"message": "Sedang berpikir..."}
   ```
   lalu
   ```json
   {"message": "Menjawab..."}
   ```
3. `event: chunk`
   ```json
   {"text": "FastAPI adalah "}
   ```
4. `event: done`
   ```json
   {"message_id": "...", "conversation_id": "...", "created_at": "..."}
   ```
5. `event: error`
   ```json
   {"message": "Terjadi kesalahan saat menghubungi AI.", "retryable": true}
   ```
