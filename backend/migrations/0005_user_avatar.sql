-- Foto de perfil guardada no próprio D1 (sem R2): JPEG/PNG de até 200 KB por usuário.
CREATE TABLE user_avatars (
  user_id       TEXT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  content_type  TEXT NOT NULL CHECK (content_type IN ('image/jpeg', 'image/png')),
  data          BLOB NOT NULL,
  updated_at    TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
