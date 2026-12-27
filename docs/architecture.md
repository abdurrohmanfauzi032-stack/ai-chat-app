# Rancangan Arsitektur

## Stack Teknologi

- **Klien:** Flutter (1 codebase untuk Windows Desktop & Android Mobile)
- **Backend API:** Python (FastAPI) + `slowapi` (rate limit) + JWT (`HS256`) + `bcrypt`
- **Database:** PostgreSQL (Neon / Supabase free tier, atau lokal)
- **AI Provider:** Google Gemini API (streaming via HTTPS)
- **Deployment:** Docker di EthioDeploy atau VPS Ubuntu

## Skema Database

### `users`
| Kolom | Tipe | Keterangan |
| --- | --- | --- |
| `id` | `UUID` | Primary Key |
| `name` | `VARCHAR(100)` | Nama pengguna |
| `email` | `VARCHAR(150)` | Unique, indexed |
| `password_hash` | `TEXT` | Hash password (`bcrypt`) |
| `created_at` | `TIMESTAMPTZ` | Waktu pembuatan |

### `conversations`
| Kolom | Tipe | Keterangan |
| --- | --- | --- |
| `id` | `UUID` | Primary Key |
| `user_id` | `UUID` | FK → `users.id` (`ON DELETE CASCADE`) |
| `title` | `VARCHAR(150)` | Judul percakapan |
| `created_at` | `TIMESTAMPTZ` | Waktu dibuat |
| `updated_at` | `TIMESTAMPTZ` | Diperbarui setiap ada pesan baru |

### `messages`
| Kolom | Tipe | Keterangan |
| --- | --- | --- |
| `id` | `UUID` | Primary Key |
| `conversation_id` | `UUID` | FK → `conversations.id` (`ON DELETE CASCADE`) |
| `role` | `VARCHAR(20)` | `'user'` atau `'assistant'` |
| `content` | `TEXT` | Isi pesan (Markdown) |
| `created_at` | `TIMESTAMPTZ` | Waktu dikirim |

## Keputusan Teknis Utama

1. **Keamanan Secret:** `GEMINI_API_KEY`, `DATABASE_URL`, dan `JWT_SECRET` hanya disimpan di backend (`.env`). Klien hanya memegang JWT di `flutter_secure_storage`.
2. **Isolasi User:** Setiap endpoint `conversations` dan `messages` wajib memfilter `user_id == current_user.id`.
3. **Context Window:** Backend mengambil 20 pesan terbaru (`ORDER BY created_at DESC LIMIT 20`), lalu membalik urutannya ke kronologis sebelum dikirim ke Gemini.
4. **Auto-Title:** Jika judul percakapan masih default (`Percakapan Baru`), pesan pertama user dipotong rapi untuk dijadikan judul otomatis.
5. **Streaming SSE:** Backend meneruskan potongan jawaban dari Gemini melalui Server-Sent Events sehingga respons terasa cepat dan interaktif.
6. **Layout Responsif:** `LayoutBuilder` menyesuaikan navigasi atas (`Obrolan` | `Riwayat`), lebar kolom baca pesan, dan jumlah kolom grid riwayat (3 kolom desktop, 2 tablet, 1 mobile).
