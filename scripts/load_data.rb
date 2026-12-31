require 'csv'
require 'sqlite3'
require 'fileutils'

BASE_DIR = File.expand_path('..', __dir__)
DATA_DIR = File.join(BASE_DIR, 'data')
DB_PATH = File.join(BASE_DIR, 'db', 'olist.db')
SCHEMA_PATH = File.join(BASE_DIR, 'sql', '01_schema.sql')

# Helpers para limpiar valores vacíos y convertir tipos
def clean_text(val)
  return nil if val.nil? || val.strip.empty?
  val.strip
end

def clean_int(val)
  v = clean_text(val)
  v ? v.to_i : nil
end

def clean_float(val)
  v = clean_text(val)
  v ? v.to_f : nil
end

# Orden de carga: primero tablas padre, luego tablas hijas (por FOREIGN KEY)
TABLES = [
  {
    name: 'customers',
    file: 'olist_customers_dataset.csv',
    columns: %w[customer_id customer_unique_id customer_zip_code_prefix customer_city customer_state],
    mapper: ->(r) {
      [clean_text(r['customer_id']), clean_text(r['customer_unique_id']),
       clean_text(r['customer_zip_code_prefix']), clean_text(r['customer_city']),
       clean_text(r['customer_state'])]
    }
  },
  {
    name: 'sellers',
    file: 'olist_sellers_dataset.csv',
    columns: %w[seller_id seller_zip_code_prefix seller_city seller_state],
    mapper: ->(r) {
      [clean_text(r['seller_id']), clean_text(r['seller_zip_code_prefix']),
       clean_text(r['seller_city']), clean_text(r['seller_state'])]
    }
  },
  {
    name: 'products',
    file: 'olist_products_dataset.csv',
    columns: %w[product_id product_category_name product_name_length product_description_length
                product_photos_qty product_weight_g product_length_cm product_height_cm product_width_cm],
    mapper: ->(r) {
      # El CSV original tiene "lenght" en vez de "length"
      [clean_text(r['product_id']), clean_text(r['product_category_name']),
       clean_int(r['product_name_lenght']), clean_int(r['product_description_lenght']),
       clean_int(r['product_photos_qty']), clean_int(r['product_weight_g']),
       clean_int(r['product_length_cm']), clean_int(r['product_height_cm']),
       clean_int(r['product_width_cm'])]
    }
  },
  {
    name: 'product_category_name_translation',
    file: 'product_category_name_translation.csv',
    columns: %w[product_category_name product_category_name_english],
    mapper: ->(r) {
      [clean_text(r['product_category_name']), clean_text(r['product_category_name_english'])]
    }
  },
  {
    name: 'geolocation',
    file: 'olist_geolocation_dataset.csv',
    columns: %w[geolocation_zip_code_prefix geolocation_lat geolocation_lng geolocation_city geolocation_state],
    mapper: ->(r) {
      [clean_text(r['geolocation_zip_code_prefix']), clean_float(r['geolocation_lat']),
       clean_float(r['geolocation_lng']), clean_text(r['geolocation_city']),
       clean_text(r['geolocation_state'])]
    }
  },
  {
    name: 'orders',
    file: 'olist_orders_dataset.csv',
    columns: %w[order_id customer_id order_status order_purchase_timestamp order_approved_at
                order_delivered_carrier_date order_delivered_customer_date order_estimated_delivery_date],
    mapper: ->(r) {
      [clean_text(r['order_id']), clean_text(r['customer_id']), clean_text(r['order_status']),
       clean_text(r['order_purchase_timestamp']), clean_text(r['order_approved_at']),
       clean_text(r['order_delivered_carrier_date']), clean_text(r['order_delivered_customer_date']),
       clean_text(r['order_estimated_delivery_date'])]
    }
  },
  {
    name: 'order_items',
    file: 'olist_order_items_dataset.csv',
    columns: %w[order_id order_item_id product_id seller_id shipping_limit_date price freight_value],
    mapper: ->(r) {
      [clean_text(r['order_id']), clean_int(r['order_item_id']), clean_text(r['product_id']),
       clean_text(r['seller_id']), clean_text(r['shipping_limit_date']),
       clean_float(r['price']), clean_float(r['freight_value'])]
    }
  },
  {
    name: 'order_payments',
    file: 'olist_order_payments_dataset.csv',
    columns: %w[order_id payment_sequential payment_type payment_installments payment_value],
    mapper: ->(r) {
      [clean_text(r['order_id']), clean_int(r['payment_sequential']),
       clean_text(r['payment_type']), clean_int(r['payment_installments']),
       clean_float(r['payment_value'])]
    }
  },
  {
    name: 'order_reviews',
    file: 'olist_order_reviews_dataset.csv',
    columns: %w[review_id order_id review_score review_comment_title review_comment_message
                review_creation_date review_answer_timestamp],
    mapper: ->(r) {
      [clean_text(r['review_id']), clean_text(r['order_id']), clean_int(r['review_score']),
       clean_text(r['review_comment_title']), clean_text(r['review_comment_message']),
       clean_text(r['review_creation_date']), clean_text(r['review_answer_timestamp'])]
    }
  }
].freeze

FileUtils.mkdir_p(File.dirname(DB_PATH))

db = SQLite3::Database.new(DB_PATH)
db.execute('PRAGMA foreign_keys = ON;')
db.execute_batch(File.read(SCHEMA_PATH))

puts "Esquema creado en #{DB_PATH}\n\n"

TABLES.each do |table|
  csv_path = File.join(DATA_DIR, table[:file])
  placeholders = Array.new(table[:columns].size, '?').join(', ')
  sql = "INSERT INTO #{table[:name]} (#{table[:columns].join(', ')}) VALUES (#{placeholders})"

  start_time = Time.now
  count = 0

  db.transaction do
    stmt = db.prepare(sql)
    CSV.foreach(csv_path, headers: true, encoding: 'bom|utf-8') do |row|
      stmt.execute(table[:mapper].call(row))
      count += 1
    end
    stmt.close
  end

  elapsed = (Time.now - start_time).round(2)
  puts format("  %-35s %10d filas  (%ss)", table[:name], count, elapsed)
end

db.close
puts "\nCarga completa."
