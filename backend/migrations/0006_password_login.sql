-- Login com senha: hash PBKDF2 no servidor, celular como segundo identificador e limite de tentativas.
ALTER TABLE users ADD COLUMN password_hash TEXT; -- 'pbkdf2-sha256$<iterações>$<salt base64>$<hash base64>'
ALTER TABLE users ADD COLUMN password_updated_at TEXT;

-- Celular (só números, 11 dígitos) é único quando preenchido. Antes, limpa duplicados de teste, se houver.
UPDATE users SET phone = NULL WHERE phone IS NOT NULL AND rowid NOT IN (SELECT MIN(rowid) FROM users WHERE phone IS NOT NULL GROUP BY phone);
CREATE UNIQUE INDEX users_phone_unique ON users(phone) WHERE phone IS NOT NULL;

-- Janela de tentativas por chave (ex.: 'lookup:ip:1.2.3.4', 'login:id:fulano@x.com').
CREATE TABLE auth_attempts (
  key           TEXT PRIMARY KEY,
  window_start  TEXT NOT NULL,
  count         INTEGER NOT NULL DEFAULT 0
);
