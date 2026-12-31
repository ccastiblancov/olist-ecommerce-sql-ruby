require 'csv'
require 'sqlite3'
require 'fileutils'

BASE_DIR = File.expand_path('..', __dir__)
DB_PATH = File.join(BASE_DIR, 'db', 'olist.db')
EXPORT_DIR = File.join(BASE_DIR, 'exports')

QUERIES = {
  'entregas_vs_resena.csv' => <<~SQL,
    WITH delivery_status AS (
        SELECT
            o.order_id,
            r.review_score,
            CASE
                WHEN DATE(o.order_delivered_customer_date) > DATE(o.order_estimated_delivery_date)
                    THEN 'Tarde'
                ELSE 'A tiempo o antes'
            END AS estado_entrega,
            julianday(o.order_delivered_customer_date) - julianday(o.order_estimated_delivery_date) AS dias_diferencia
        FROM orders o
        JOIN order_reviews r ON o.order_id = r.order_id
        WHERE o.order_status = 'delivered'
          AND o.order_delivered_customer_date IS NOT NULL
          AND o.order_estimated_delivery_date IS NOT NULL
    )
    SELECT
        estado_entrega,
        COUNT(*) AS total_resenas,
        ROUND(AVG(review_score), 2) AS calificacion_promedio,
        ROUND(AVG(dias_diferencia), 1) AS promedio_dias_vs_estimado
    FROM delivery_status
    GROUP BY estado_entrega
    ORDER BY calificacion_promedio DESC;
  SQL

  'categorias_ventas.csv' => <<~SQL,
    SELECT
        COALESCE(t.product_category_name_english, p.product_category_name, 'sin_categoria') AS categoria,
        COUNT(DISTINCT oi.order_id) AS total_pedidos,
        COUNT(*) AS total_items,
        ROUND(SUM(oi.price), 2) AS ingresos_totales,
        ROUND(SUM(oi.price) / COUNT(DISTINCT oi.order_id), 2) AS ticket_promedio
    FROM order_items oi
    JOIN orders o ON oi.order_id = o.order_id
    JOIN products p ON oi.product_id = p.product_id
    LEFT JOIN product_category_name_translation t
        ON p.product_category_name = t.product_category_name
    WHERE o.order_status = 'delivered'
    GROUP BY categoria
    ORDER BY ingresos_totales DESC;
  SQL

  'ventas_mensuales.csv' => <<~SQL,
    WITH order_revenue AS (
        SELECT
            order_id,
            SUM(price + freight_value) AS total_pedido
        FROM order_items
        GROUP BY order_id
    )
    SELECT
        strftime('%Y-%m', o.order_purchase_timestamp) AS mes,
        COUNT(*) AS total_pedidos,
        ROUND(SUM(COALESCE(r.total_pedido, 0)), 2) AS ingresos_con_envio,
        ROUND(AVG(COALESCE(r.total_pedido, 0)), 2) AS ticket_promedio
    FROM orders o
    LEFT JOIN order_revenue r ON o.order_id = r.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY mes
    ORDER BY mes;
  SQL

  'metodos_pago.csv' => <<~SQL,
    SELECT
        payment_type AS metodo_pago,
        COUNT(*) AS total_pagos,
        ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS porcentaje_participacion,
        ROUND(SUM(payment_value), 2) AS monto_total,
        ROUND(AVG(payment_installments), 1) AS cuotas_promedio
    FROM order_payments
    GROUP BY payment_type
    ORDER BY total_pagos DESC;
  SQL

  'entregas_por_estado.csv' => <<~SQL
    SELECT
        c.customer_state AS estado,
        COUNT(*) AS total_pedidos,
        ROUND(AVG(julianday(o.order_delivered_customer_date) - julianday(o.order_purchase_timestamp)), 1) AS dias_promedio_entrega,
        ROUND(
            100.0 * SUM(
                CASE
                    WHEN DATE(o.order_delivered_customer_date) > DATE(o.order_estimated_delivery_date) THEN 1
                    ELSE 0
                END
            ) / COUNT(*),
            2
        ) AS porcentaje_tarde
    FROM orders o
    JOIN customers c ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
      AND o.order_estimated_delivery_date IS NOT NULL
    GROUP BY c.customer_state
    ORDER BY total_pedidos DESC;
  SQL
}.freeze

FileUtils.mkdir_p(EXPORT_DIR)
db = SQLite3::Database.new(DB_PATH)

puts "Exportando tablas para Power BI...\n\n"

QUERIES.each do |filename, sql|
  columns, *rows = db.execute2(sql)
  output_path = File.join(EXPORT_DIR, filename)

  CSV.open(output_path, 'w', encoding: 'utf-8') do |csv|
    csv << columns
    rows.each { |row| csv << row }
  end

  puts format("  %-28s %6d filas", filename, rows.size)
end

db.close
puts "\nListo. Archivos guardados en: #{EXPORT_DIR}"
