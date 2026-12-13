-- Foto do produto por URL externa (ex.: CDN do fornecedor), enquanto o R2 estiver desligado.
ALTER TABLE products ADD COLUMN image_url TEXT;
