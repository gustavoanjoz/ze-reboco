-- Dados de exemplo para os campos do benchmark. Só UPDATEs: pode rodar de novo sem problema.
UPDATE stores SET prep_minutes = 15, car_delivery_fee_cents = 1990, free_delivery_over_cents = 15000,
                  moto_max_weight_g = 20000, moto_max_length_cm = 60
WHERE id = 's_exemplo';

UPDATE products SET brand = 'Tigre', sku = 'VR18', weight_g = 40, length_cm = 8, width_cm = 8, height_cm = 2,
  attributes = '{"largura_mm":18,"comprimento_m":25}' WHERE id = 'p_veda';
UPDATE products SET brand = 'Tigre', sku = 'JS25', weight_g = 20, length_cm = 5, width_cm = 5, height_cm = 3,
  attributes = '{"bitola_mm":25,"angulo_graus":90,"tipo":"soldável"}' WHERE id = 'p_joelho';
UPDATE products SET brand = 'Sil', sku = 'FF25', weight_g = 30,
  attributes = '{"secao_mm2":2.5,"cor":"azul","tensao":"750V"}' WHERE id = 'p_fio';
UPDATE products SET brand = 'Tramontina', sku = 'TM10', weight_g = 90, length_cm = 12, width_cm = 8, height_cm = 4,
  attributes = '{"corrente_a":10,"padrao":"2P+T","cor":"branco"}' WHERE id = 'p_tomada';
UPDATE products SET brand = 'Fischer', sku = 'BU8', weight_g = 60, length_cm = 15, width_cm = 8, height_cm = 3,
  attributes = '{"diametro_mm":8,"quantidade":10}' WHERE id = 'p_bucha';
UPDATE products SET brand = 'Atlas', sku = 'RL23', weight_g = 250, length_cm = 30, width_cm = 23, height_cm = 8,
  attributes = '{"largura_cm":23,"pelo":"lã"}' WHERE id = 'p_rolo';
UPDATE products SET brand = 'Quartzolit', sku = 'AC1-20', weight_g = 20000, length_cm = 50, width_cm = 35, height_cm = 10,
  attributes = '{"tipo":"AC-I","peso_kg":20}' WHERE id = 'p_argamassa';
