-- Login com Google: a tabela de identidades passa a aceitar o provedor 'google'.
-- SQLite não altera CHECK, então a tabela é recriada com os mesmos dados.
PRAGMA defer_foreign_keys = on;

CREATE TABLE auth_identities_new (
  provider          TEXT NOT NULL CHECK (provider IN ('apple', 'email', 'google')),
  provider_subject  TEXT NOT NULL,
  user_id           TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at        TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  PRIMARY KEY (provider, provider_subject)
);

INSERT INTO auth_identities_new (provider, provider_subject, user_id, created_at)
SELECT provider, provider_subject, user_id, created_at FROM auth_identities;

DROP TABLE auth_identities;
ALTER TABLE auth_identities_new RENAME TO auth_identities;

PRAGMA defer_foreign_keys = off;
