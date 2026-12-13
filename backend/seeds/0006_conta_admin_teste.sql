-- Conta de TESTE do app: admin@example.com / senha 123456 (pedido do app, 13/12/2026).
-- Papel 'customer' de propósito: a senha é pública, então a conta não gerencia lojas nem pedidos dos outros.
-- Só para o modo de teste: apagar antes de abrir para clientes.
INSERT OR IGNORE INTO users (id, name, email, role) VALUES ('u_admin_teste', 'Admin (teste)', 'admin@example.com', 'customer');
INSERT OR IGNORE INTO auth_identities (provider, provider_subject, user_id)
SELECT 'email', 'admin@example.com', id FROM users WHERE email = 'admin@example.com';
UPDATE users SET password_hash = 'pbkdf2-sha256$30000$emVyZWJvY28tc2VlZC0wMQ==$ibpMwKgylyFYE4Aqqxn8mJkmjWJ5+Ih+vz5dkaHhaJ0=', password_updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
WHERE email = 'admin@example.com' AND password_hash IS NULL;
