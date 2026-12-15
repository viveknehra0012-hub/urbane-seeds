#!/usr/bin/env ruby
# frozen_string_literal: true

require 'json'
require 'openssl'
require 'securerandom'
require 'fileutils'
require 'open3'

DB_PATH = File.expand_path('urbane_seeds.sqlite3', __dir__)

def hash_password(password, salt = SecureRandom.hex(16))
  digest = OpenSSL::PKCS5.pbkdf2_hmac(password, salt, 20_000, 32, OpenSSL::Digest::SHA256.new).unpack1('H*')
  "#{salt}:#{digest}"
end

def sql_escape(val)
  return 'NULL' if val.nil?
  return val.to_s if val.is_a?(Integer) || val.is_a?(Float)
  "'#{val.to_s.gsub("'", "''")}'"
end

def run_sql(sql)
  stdout, stderr, status = Open3.capture3('sqlite3', DB_PATH, stdin_data: sql)
  unless status.success?
    raise "SQLite error: #{stderr}\nSQL:\n#{sql[0..500]}"
  end
  stdout
end

FileUtils.rm_f(DB_PATH) if ARGV.include?('--reset')

schema_sql = <<~SQL
  PRAGMA foreign_keys = ON;

  CREATE TABLE IF NOT EXISTS users (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    email TEXT UNIQUE NOT NULL,
    name TEXT NOT NULL,
    role TEXT NOT NULL DEFAULT 'admin',
    password_hash TEXT NOT NULL,
    created_at TEXT NOT NULL DEFAULT (datetime('now'))
  );

  CREATE TABLE IF NOT EXISTS products (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    handle TEXT UNIQUE NOT NULL,
    name TEXT NOT NULL,
    local_name TEXT DEFAULT '',
    season TEXT NOT NULL,
    is_kit INTEGER NOT NULL DEFAULT 0,
    weight_label TEXT NOT NULL,
    weight_grams INTEGER NOT NULL DEFAULT 25,
    price_inr INTEGER NOT NULL,
    compare_at_inr INTEGER,
    stock INTEGER NOT NULL DEFAULT 100,
    sowing_period TEXT NOT NULL,
    sowing_depth TEXT NOT NULL,
    germination_days TEXT NOT NULL,
    harvest_days TEXT NOT NULL,
    sowing_method TEXT NOT NULL,
    short_summary TEXT NOT NULL,
    description TEXT NOT NULL,
    growing_guide TEXT NOT NULL,
    kit_contents_json TEXT NOT NULL DEFAULT '[]',
    highlights_json TEXT NOT NULL DEFAULT '[]',
    image_url TEXT NOT NULL,
    shopify_variant_gid TEXT DEFAULT '',
    active INTEGER NOT NULL DEFAULT 1,
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at TEXT NOT NULL DEFAULT (datetime('now'))
  );

  CREATE TABLE IF NOT EXISTS faqs (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    faq_number INTEGER NOT NULL,
    category_code TEXT NOT NULL,
    category_title TEXT NOT NULL,
    question TEXT NOT NULL,
    bullets_json TEXT NOT NULL
  );

  CREATE TABLE IF NOT EXISTS settings (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL
  );

  CREATE TABLE IF NOT EXISTS orders (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    order_number TEXT UNIQUE NOT NULL,
    customer_name TEXT NOT NULL,
    customer_email TEXT NOT NULL,
    customer_phone TEXT NOT NULL,
    shipping_address TEXT NOT NULL,
    city TEXT NOT NULL,
    state TEXT NOT NULL,
    pincode TEXT NOT NULL,
    subtotal_inr INTEGER NOT NULL,
    shipping_inr INTEGER NOT NULL,
    total_inr INTEGER NOT NULL,
    payment_method TEXT NOT NULL,
    payment_status TEXT NOT NULL DEFAULT 'Paid',
    payment_reference TEXT DEFAULT '',
    fulfillment_status TEXT NOT NULL DEFAULT 'Processing',
    notes TEXT DEFAULT '',
    created_at TEXT NOT NULL DEFAULT (datetime('now'))
  );

  CREATE TABLE IF NOT EXISTS order_items (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    order_id INTEGER NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    product_id INTEGER,
    product_name TEXT NOT NULL,
    season TEXT NOT NULL,
    weight_label TEXT NOT NULL,
    unit_price_inr INTEGER NOT NULL,
    quantity INTEGER NOT NULL,
    line_total_inr INTEGER NOT NULL
  );
SQL

run_sql(schema_sql)

# Seed admin user if none exists
existing_users = run_sql("SELECT COUNT(*) FROM users;").strip.to_i
if existing_users == 0
  admin_hash = hash_password('UrbaneSeeds@2026')
  run_sql(<<~SQL)
    INSERT INTO users (email, name, role, password_hash)
    VALUES ('admin@urbaneseeds.in', 'Urbane Krishi Admin', 'admin', #{sql_escape(admin_hash)});
  SQL
end

# Seed settings
default_settings = {
  'store_name' => 'Urbane Seeds',
  'company_name' => 'Urbane Krishi Private Limited',
  'tagline' => 'Urbane Seeds – A Greener Way to Grow!',
  'support_email' => 'experts@urbaneseeds.in',
  'support_phone' => '+91 98110 42026',
  'currency' => 'INR',
  'currency_symbol' => '₹',
  'free_shipping_threshold' => '499',
  'shipping_fee' => '49',
  'razorpay_key_id' => 'rzp_test_urbane_seeds_demo',
  'razorpay_mode' => 'test',
  'upi_id' => 'urbaneseeds@icici',
  'cod_enabled' => 'true',
  'upi_enabled' => 'true',
  'card_enabled' => 'true',
  'shopify_store_domain' => '',
  'shopify_storefront_token' => '',
  'shopify_checkout_enabled' => 'false'
}

default_settings.each do |k, v|
  run_sql("INSERT OR IGNORE INTO settings (key, value) VALUES (#{sql_escape(k)}, #{sql_escape(v)});")
end

# Seed 36 Products (3 Kits + 33 Season-Wise Packets)
products = [
  # 3 Seasonal Seed Kits
  {
    handle: 'summer-season-seed-kit',
    name: 'Summer Season Seed Kit (8 Varieties)',
    local_name: 'Complete February–March Kitchen Garden Collection',
    season: 'Summer',
    is_kit: 1,
    weight_label: '250 g (8 Packets)',
    weight_grams: 250,
    price_inr: 399,
    compare_at_inr: 499,
    stock: 75,
    sowing_period: 'February–March',
    sowing_depth: '2–3 cm',
    germination_days: '5–10 days',
    harvest_days: '45–120 days',
    sowing_method: 'Direct Sowing & Overnight Soak (Gourds)',
    short_summary: 'Specially curated Summer Seed Kit with 8 separately packed warm-season vegetables for balconies, terraces, and backyards.',
    description: 'A complete February–March kitchen garden collection bringing commercial-grade, high-germination-potential seeds in 8 individually sealed home-sized pouches. Backed by Urbane Krishi’s 30+ years of agricultural consultancy, each kit includes step-by-step sowing & growing guides plus direct phone and email access to agricultural experts.',
    highlights: [
      '8 individually packed seasonal seed pouches (250 g total)',
      'Commercial-grade, high-germination-potential varieties',
      'Step-by-step soil, sowing depth & irrigation guide included',
      'Direct phone & email access to Urbane Krishi agricultural experts'
    ],
    growing_guide: "1. Prepare loose, well-drained sandy loam soil enriched with 2–3 kg well-decomposed FYM or 0.5–1 kg vermicompost per sq. m.\n2. Soak Bitter Gourd and Bottle Gourd seeds overnight before sowing 2–3 cm deep.\n3. Sow Okra, Cucumber, Ridge Gourd, Pumpkin, Summer Squash, and French Beans directly at 2–3 cm depth during February–March.\n4. Provide trellis or climbing support for gourds and cucumbers; irrigate gently in the early morning.",
    image_url: '/images/seeds/kit-summer.jpg',
    sort_order: 1
  },
  {
    handle: 'rainy-season-seed-kit',
    name: 'Rainy Season Seed Kit (12 Varieties)',
    local_name: 'Complete June–September Monsoon Garden Collection',
    season: 'Rainy',
    is_kit: 1,
    weight_label: '375 g (12 Packets)',
    weight_grams: 375,
    price_inr: 549,
    compare_at_inr: 680,
    stock: 65,
    sowing_period: 'June–September',
    sowing_depth: '0.5–3 cm (crop-specific)',
    germination_days: '5–10 days',
    harvest_days: '45–120 days',
    sowing_method: 'Direct Sowing & Nursery Transplanting',
    short_summary: 'Specially curated Rainy Season Seed Kit with 12 individually packed monsoon-thriving vegetables, gourds, and Kharif nursery crops.',
    description: 'A complete June–September monsoon kitchen garden kit containing 12 separately packed vegetable varieties selected for Kharif resilience. Includes both direct-sow climbers/pods and nursery-transplanted fruiting & cole crops, paired with our Step-by-Step Sowing & Growing Guide and direct access to agricultural experts.',
    highlights: [
      '12 individually packed monsoon seed pouches (375 g total)',
      'Balanced mix of direct-sow gourds, okra, beans & nursery crops',
      'Includes raised-bed drainage & monsoon plant-care instructions',
      'Direct phone & email access to Urbane Krishi agricultural experts'
    ],
    growing_guide: "1. Build raised beds with proper drainage to prevent monsoon waterlogging.\n2. Raise Brinjal (Jun–Jul), Onion (Jun), and Cabbage/Cauliflower (Aug–Sep) in nurseries at 0.5 cm depth before transplanting.\n3. Direct sow Okra, Cucumber, Gourds, Pumpkin, Squash (Jun–Jul) and French Beans (Aug–Sep) at 2–3 cm depth.\n4. Inspect regularly during rains and use neem-based pest protection if needed.",
    image_url: '/images/seeds/kit-rainy.jpg',
    sort_order: 2
  },
  {
    handle: 'winter-season-seed-kit',
    name: 'Winter Season Seed Kit (13 Varieties)',
    local_name: 'Complete September–November Rabi Kitchen Garden Collection',
    season: 'Winter',
    is_kit: 1,
    weight_label: '460 g (13 Packets)',
    weight_grams: 460,
    price_inr: 599,
    compare_at_inr: 749,
    stock: 80,
    sowing_period: 'September–November',
    sowing_depth: '0.5–5 cm (crop-specific)',
    germination_days: '5–14 days',
    harvest_days: '30–120 days',
    sowing_method: 'Direct Sowing & Nursery Transplanting',
    short_summary: 'Specially curated Winter Seed Kit with 13 separately packed cool-season roots, leafy greens, pods, and cole crops.',
    description: 'A complete September–November Rabi kitchen garden collection featuring 13 individually packed winter classics—from crisp roots and multi-cut leafy greens to fruiting tomatoes, chillies, and cole crops. Comes with step-by-step sowing & growing instructions and direct agricultural expert guidance.',
    highlights: [
      '13 individually packed winter seed pouches (460 g total)',
      'Covers leafy greens, roots, pods, tomatoes, chillies & cole crops',
      'Step-by-step nursery & direct-sowing instructions included',
      'Direct phone & email access to Urbane Krishi agricultural experts'
    ],
    growing_guide: "1. Prepare stone-free, loose, well-drained soil with compost and vermicompost.\n2. Direct sow roots and greens (Radish, Carrot, Coriander, Palak, Kasuri Methi, Beetroot, Turnip, Peas) at crop-recommended depths.\n3. Raise Tomato, Chilli, Cabbage, Cauliflower, and Rabi Onion in nurseries at 0.5 cm depth before transplanting.\n4. Protect delicate seedlings during extreme cold nights with crop covers.",
    image_url: '/images/seeds/kit-winter.jpg',
    sort_order: 3
  },

  # 1. SUMMER SEASON SEEDS (8)
  {
    handle: 'summer-okra-bhindi-50g',
    name: 'Okra (Bhindi)',
    local_name: 'Bhindi · Summer Edition',
    season: 'Summer',
    is_kit: 0,
    weight_label: '50 g',
    weight_grams: 50,
    price_inr: 69,
    compare_at_inr: 85,
    stock: 120,
    sowing_period: 'February–March',
    sowing_depth: '2–3 cm',
    germination_days: '5–10 days',
    harvest_days: '45–60 days',
    sowing_method: 'Direct Sowing',
    short_summary: 'Commercial-grade summer Okra (Bhindi) seeds for fast germination and tender pods.',
    description: 'Sow seeds directly at 2–3 cm depth during February–March. First harvesting can be done in approximately 45–60 days. Ideal for sunny balconies, grow bags, and kitchen garden beds.',
    growing_guide: 'Sow directly at 2–3 cm depth in loose, well-drained soil enriched with compost. Keep soil moist until germination. Harvest tender pods regularly to encourage continuous fruiting.',
    image_url: '/images/seeds/okra.jpg',
    sort_order: 10
  },
  {
    handle: 'summer-cucumber-kheera-50g',
    name: 'Cucumber (Kheera)',
    local_name: 'Kheera · Summer Edition',
    season: 'Summer',
    is_kit: 0,
    weight_label: '50 g',
    weight_grams: 50,
    price_inr: 75,
    compare_at_inr: 95,
    stock: 110,
    sowing_period: 'February–March',
    sowing_depth: '2–3 cm',
    germination_days: '5–10 days',
    harvest_days: '45–60 days',
    sowing_method: 'Direct Pit Sowing',
    short_summary: 'Crisp summer Cucumber (Kheera) seeds suited for climbing trellises and terrace pots.',
    description: 'Sow 2–3 seeds per pit at 2–3 cm depth. Provide climbing support; first harvesting starts in approximately 45–60 days.',
    growing_guide: 'Sow 2–3 seeds per pit at 2–3 cm depth during February–March. Install bamboo sticks, ropes, or a trellis for vertical growth and clean fruit development. Water regularly during flowering and fruiting.',
    image_url: '/images/seeds/cucumber.jpg',
    sort_order: 11
  },
  {
    handle: 'summer-bitter-gourd-karela-25g',
    name: 'Bitter Gourd (Karela)',
    local_name: 'Karela · Summer Edition',
    season: 'Summer',
    is_kit: 0,
    weight_label: '25 g',
    weight_grams: 25,
    price_inr: 65,
    compare_at_inr: 80,
    stock: 95,
    sowing_period: 'February–March',
    sowing_depth: '2–3 cm',
    germination_days: '5–10 days',
    harvest_days: '60+ days',
    sowing_method: 'Soak Overnight & Direct Sow',
    short_summary: 'High-germination Bitter Gourd (Karela) seeds for summer trellises and backyard gardens.',
    description: 'Soak seeds overnight and sow 2–3 cm deep. Provide trellis support; harvesting starts around 60 days onwards.',
    growing_guide: 'Soak seeds overnight in clean water to soften the seed coat, then sow 2–3 cm deep during February–March. Provide sturdy trellis support and early-morning irrigation.',
    image_url: '/images/seeds/bitter-gourd.jpg',
    sort_order: 12
  },
  {
    handle: 'summer-bottle-gourd-lauki-25g',
    name: 'Bottle Gourd (Lauki/Ghiya)',
    local_name: 'Lauki / Ghiya · Summer Edition',
    season: 'Summer',
    is_kit: 0,
    weight_label: '25 g',
    weight_grams: 25,
    price_inr: 65,
    compare_at_inr: 80,
    stock: 100,
    sowing_period: 'February–March',
    sowing_depth: '2–3 cm',
    germination_days: '5–10 days',
    harvest_days: '60+ days',
    sowing_method: 'Soak Overnight & Direct Sow',
    short_summary: 'Vigorous summer Bottle Gourd (Lauki/Ghiya) seeds producing tender, nutritious gourds.',
    description: 'Soak seeds overnight and sow 2–3 cm deep. Maintain regular irrigation; harvesting starts around 60 days onwards.',
    growing_guide: 'Soak seeds overnight before sowing 2–3 cm deep in fertile compost-amended soil. Provide climbing support and maintain regular moisture during hot summer months.',
    image_url: '/images/seeds/bottle-gourd.jpg',
    sort_order: 13
  },
  {
    handle: 'summer-ridge-gourd-tori-25g',
    name: 'Ridge Gourd (Tori)',
    local_name: 'Tori · Summer Edition',
    season: 'Summer',
    is_kit: 0,
    weight_label: '25 g',
    weight_grams: 25,
    price_inr: 65,
    compare_at_inr: 80,
    stock: 90,
    sowing_period: 'February–March',
    sowing_depth: '2–3 cm',
    germination_days: '5–10 days',
    harvest_days: '60–70 days',
    sowing_method: 'Direct Sowing',
    short_summary: 'Reliable summer Ridge Gourd (Tori) seeds for home trellises and raised beds.',
    description: 'Directly sow seeds at 2–3 cm depth and provide climbing support. Harvesting starts in approximately 60–70 days.',
    growing_guide: 'Directly sow seeds at 2–3 cm depth in sunny beds or large containers. Guide vines onto a trellis or wooden support; harvest tender fruits regularly.',
    image_url: '/images/seeds/ridge-gourd.svg',
    sort_order: 14
  },
  {
    handle: 'summer-pumpkin-kaddu-25g',
    name: 'Pumpkin (Kaddu)',
    local_name: 'Kaddu · Summer Edition',
    season: 'Summer',
    is_kit: 0,
    weight_label: '25 g',
    weight_grams: 25,
    price_inr: 69,
    compare_at_inr: 85,
    stock: 85,
    sowing_period: 'February–March',
    sowing_depth: '2–3 cm',
    germination_days: '5–10 days',
    harvest_days: '90–120 days',
    sowing_method: 'Direct Sowing',
    short_summary: 'Heavy-yielding summer Pumpkin (Kaddu) seeds suited for open beds and spacious terraces.',
    description: 'Directly sow seeds at 2–3 cm depth, allowing sufficient space for vine growth. Harvesting takes approximately 90–120 days.',
    growing_guide: 'Directly sow seeds at 2–3 cm depth with generous spacing for spreading vines. Enrich soil with well-decomposed FYM and vermicompost.',
    image_url: '/images/seeds/pumpkin.jpg',
    sort_order: 15
  },
  {
    handle: 'summer-squash-25g',
    name: 'Summer Squash',
    local_name: 'Chappan Kaddu · Summer Edition',
    season: 'Summer',
    is_kit: 0,
    weight_label: '25 g',
    weight_grams: 25,
    price_inr: 79,
    compare_at_inr: 99,
    stock: 80,
    sowing_period: 'February–March',
    sowing_depth: '2–3 cm',
    germination_days: '5–10 days',
    harvest_days: '45–60 days',
    sowing_method: 'Direct Sowing',
    short_summary: 'Quick-maturing Summer Squash seeds ideal for tender harvests in 45–60 days.',
    description: 'Directly sow seeds at 2–3 cm depth and maintain adequate soil moisture. Tender fruits are ready in approximately 45–60 days.',
    growing_guide: 'Directly sow seeds at 2–3 cm depth in well-drained soil. Keep moisture balanced without waterlogging and harvest fruits while young and tender.',
    image_url: '/images/seeds/summer-squash.svg',
    sort_order: 16
  },
  {
    handle: 'summer-french-beans-25g',
    name: 'French Beans',
    local_name: 'Faras Beans · Summer Edition',
    season: 'Summer',
    is_kit: 0,
    weight_label: '25 g',
    weight_grams: 25,
    price_inr: 69,
    compare_at_inr: 85,
    stock: 105,
    sowing_period: 'February–March',
    sowing_depth: '2–3 cm',
    germination_days: '5–10 days',
    harvest_days: '50–70 days',
    sowing_method: 'Direct Sowing',
    short_summary: 'Crisp, prolific French Beans seeds for spring-summer kitchen garden beds and grow bags.',
    description: 'Directly sow seeds at 2–3 cm depth during February–March. First harvesting can be expected in approximately 50–70 days.',
    growing_guide: 'Directly sow seeds at 2–3 cm depth in full sun during February–March. Pick green pods regularly to prolong harvest.',
    image_url: '/images/seeds/french-beans.jpg',
    sort_order: 17
  },

  # 2. RAINY SEASON SEEDS (12)
  {
    handle: 'rainy-brinjal-baingan-10g',
    name: 'Brinjal (Baingan)',
    local_name: 'Baingan · Rainy Season',
    season: 'Rainy',
    is_kit: 0,
    weight_label: '10 g',
    weight_grams: 10,
    price_inr: 59,
    compare_at_inr: 75,
    stock: 115,
    sowing_period: 'June–July',
    sowing_depth: '0.5 cm (Nursery)',
    germination_days: '5–10 days',
    harvest_days: '60–90 days after transplanting',
    sowing_method: 'Nursery Transplanting (30–40 days)',
    short_summary: 'High-potential Rainy Season Brinjal (Baingan) seeds raised via nursery seedlings.',
    description: 'Raise nursery seedlings during June–July at approximately 0.5 cm depth and transplant after 30–40 days. First harvesting starts in approximately 60–90 days after transplanting.',
    growing_guide: 'Sow in a well-drained nursery tray or raised bed at ~0.5 cm depth during June–July. Transplant healthy seedlings after 30–40 days and support with balanced organic nutrition.',
    image_url: '/images/seeds/brinjal.jpg',
    sort_order: 20
  },
  {
    handle: 'rainy-okra-bhindi-50g',
    name: 'Okra (Bhindi) – Monsoon',
    local_name: 'Bhindi · Rainy Season',
    season: 'Rainy',
    is_kit: 0,
    weight_label: '50 g',
    weight_grams: 50,
    price_inr: 69,
    compare_at_inr: 85,
    stock: 120,
    sowing_period: 'June–July',
    sowing_depth: '2–3 cm',
    germination_days: '5–10 days',
    harvest_days: '45–60 days',
    sowing_method: 'Direct Sowing',
    short_summary: 'Kharif/Rainy Season Okra (Bhindi) seeds selected for monsoon vigour and tender pods.',
    description: 'Directly sow seeds at 2–3 cm depth during June–July. First harvesting starts in approximately 45–60 days.',
    growing_guide: 'Sow directly at 2–3 cm depth on raised beds during June–July to ensure clean drainage during heavy rainfall. Harvest pods regularly at the tender stage.',
    image_url: '/images/seeds/okra.jpg',
    sort_order: 21
  },
  {
    handle: 'rainy-cucumber-kheera-50g',
    name: 'Cucumber (Kheera) – Monsoon',
    local_name: 'Kheera · Rainy Season',
    season: 'Rainy',
    is_kit: 0,
    weight_label: '50 g',
    weight_grams: 50,
    price_inr: 75,
    compare_at_inr: 95,
    stock: 100,
    sowing_period: 'June–July',
    sowing_depth: '2–3 cm',
    germination_days: '5–10 days',
    harvest_days: '45–60 days',
    sowing_method: 'Direct Pit Sowing',
    short_summary: 'Monsoon-ready Cucumber (Kheera) seeds for vertical trellises in June–July.',
    description: 'Directly sow 2–3 seeds per pit at 2–3 cm depth during June–July. First harvesting starts in approximately 45–60 days.',
    growing_guide: 'Sow 2–3 seeds per pit at 2–3 cm depth during June–July on well-drained beds. Provide climbing support to keep fruits off damp soil.',
    image_url: '/images/seeds/cucumber.jpg',
    sort_order: 22
  },
  {
    handle: 'rainy-bitter-gourd-karela-25g',
    name: 'Bitter Gourd (Karela) – Monsoon',
    local_name: 'Karela · Rainy Season',
    season: 'Rainy',
    is_kit: 0,
    weight_label: '25 g',
    weight_grams: 25,
    price_inr: 65,
    compare_at_inr: 80,
    stock: 95,
    sowing_period: 'June–July',
    sowing_depth: '2–3 cm',
    germination_days: '5–10 days',
    harvest_days: '60+ days',
    sowing_method: 'Soak Overnight & Direct Sow',
    short_summary: 'Monsoon Bitter Gourd (Karela) seeds suited for June–July sowing on trellises.',
    description: 'Soak seeds overnight and sow at 2–3 cm depth during June–July. Provide trellis support; harvesting starts around 60 days onwards.',
    growing_guide: 'Soak seeds overnight and sow at 2–3 cm depth during June–July. Ensure raised beds for monsoon drainage and provide trellis support.',
    image_url: '/images/seeds/bitter-gourd.jpg',
    sort_order: 23
  },
  {
    handle: 'rainy-bottle-gourd-lauki-25g',
    name: 'Bottle Gourd (Lauki/Ghiya) – Monsoon',
    local_name: 'Lauki / Ghiya · Rainy Season',
    season: 'Rainy',
    is_kit: 0,
    weight_label: '25 g',
    weight_grams: 25,
    price_inr: 65,
    compare_at_inr: 80,
    stock: 100,
    sowing_period: 'June–July',
    sowing_depth: '2–3 cm',
    germination_days: '5–10 days',
    harvest_days: '60+ days',
    sowing_method: 'Soak Overnight & Direct Sow',
    short_summary: 'Rainy Season Bottle Gourd (Lauki/Ghiya) seeds for lush monsoon vines.',
    description: 'Soak seeds overnight and sow at 2–3 cm depth during June–July. Harvest tender fruits from approximately 60 days onwards.',
    growing_guide: 'Soak seeds overnight before sowing at 2–3 cm depth in June–July. Support vines with bamboo or rope trellises.',
    image_url: '/images/seeds/bottle-gourd.jpg',
    sort_order: 24
  },
  {
    handle: 'rainy-ridge-gourd-tori-25g',
    name: 'Ridge Gourd (Tori) – Monsoon',
    local_name: 'Tori · Rainy Season',
    season: 'Rainy',
    is_kit: 0,
    weight_label: '25 g',
    weight_grams: 25,
    price_inr: 65,
    compare_at_inr: 80,
    stock: 90,
    sowing_period: 'June–July',
    sowing_depth: '2–3 cm',
    germination_days: '5–10 days',
    harvest_days: '60–70 days',
    sowing_method: 'Direct Sowing',
    short_summary: 'Prolific monsoon Ridge Gourd (Tori) seeds for June–July terrace and backyard sowing.',
    description: 'Directly sow seeds at 2–3 cm depth during June–July. Provide climbing support; harvesting starts in approximately 60–70 days.',
    growing_guide: 'Sow directly at 2–3 cm depth during June–July. Provide climbing support and avoid waterlogging around roots.',
    image_url: '/images/seeds/ridge-gourd.svg',
    sort_order: 25
  },
  {
    handle: 'rainy-pumpkin-kaddu-25g',
    name: 'Pumpkin (Kaddu) – Monsoon',
    local_name: 'Kaddu · Rainy Season',
    season: 'Rainy',
    is_kit: 0,
    weight_label: '25 g',
    weight_grams: 25,
    price_inr: 69,
    compare_at_inr: 85,
    stock: 85,
    sowing_period: 'June–July',
    sowing_depth: '2–3 cm',
    germination_days: '5–10 days',
    harvest_days: '90–120 days',
    sowing_method: 'Direct Sowing',
    short_summary: 'Kharif Pumpkin (Kaddu) seeds adapted for rainy season growth and rich harvests.',
    description: 'Directly sow seeds at 2–3 cm depth during June–July. Allow sufficient space for vine growth; harvesting takes approximately 90–120 days.',
    growing_guide: 'Direct sow at 2–3 cm depth in June–July with generous spacing and well-drained raised mounds.',
    image_url: '/images/seeds/pumpkin.jpg',
    sort_order: 26
  },
  {
    handle: 'rainy-summer-squash-25g',
    name: 'Summer Squash – Monsoon',
    local_name: 'Chappan Kaddu · Rainy Season',
    season: 'Rainy',
    is_kit: 0,
    weight_label: '25 g',
    weight_grams: 25,
    price_inr: 79,
    compare_at_inr: 99,
    stock: 75,
    sowing_period: 'June–July',
    sowing_depth: '2–3 cm',
    germination_days: '5–10 days',
    harvest_days: '45–60 days',
    sowing_method: 'Direct Sowing',
    short_summary: 'Fast-growing Summer Squash seeds suitable for June–July monsoon sowing.',
    description: 'Directly sow seeds at 2–3 cm depth during June–July. Maintain adequate soil moisture; tender fruits are ready in approximately 45–60 days.',
    growing_guide: 'Sow directly at 2–3 cm depth during June–July in raised, well-drained beds. Harvest fruits while tender.',
    image_url: '/images/seeds/summer-squash.svg',
    sort_order: 27
  },
  {
    handle: 'rainy-french-beans-25g',
    name: 'French Beans – Late Monsoon',
    local_name: 'Faras Beans · Rainy Season',
    season: 'Rainy',
    is_kit: 0,
    weight_label: '25 g',
    weight_grams: 25,
    price_inr: 69,
    compare_at_inr: 85,
    stock: 100,
    sowing_period: 'August–September',
    sowing_depth: '2–3 cm',
    germination_days: '5–10 days',
    harvest_days: '50–70 days',
    sowing_method: 'Direct Sowing',
    short_summary: 'Late-monsoon French Beans seeds ideal for August–September sowing.',
    description: 'Directly sow seeds at 2–3 cm depth during August–September. First harvesting can be expected in approximately 50–70 days.',
    growing_guide: 'Directly sow at 2–3 cm depth during August–September in well-drained compost-enriched beds.',
    image_url: '/images/seeds/french-beans.jpg',
    sort_order: 28
  },
  {
    handle: 'rainy-cabbage-patta-gobhi-10g',
    name: 'Cabbage (Patta Gobhi) – Rainy/Early',
    local_name: 'Patta Gobhi · Rainy Season',
    season: 'Rainy',
    is_kit: 0,
    weight_label: '10 g',
    weight_grams: 10,
    price_inr: 65,
    compare_at_inr: 80,
    stock: 90,
    sowing_period: 'August–September',
    sowing_depth: '0.5 cm (Nursery)',
    germination_days: '5–10 days',
    harvest_days: '60–100 days after transplanting',
    sowing_method: 'Nursery Transplanting (25–35 days)',
    short_summary: 'Early-season Cabbage (Patta Gobhi) seeds for August–September nursery raising.',
    description: 'Raise nursery seedlings during August–September at 0.5 cm depth and transplant after 25–35 days. Harvesting takes approximately 60–100 days after transplanting.',
    growing_guide: 'Sow in a protected nursery bed at 0.5 cm depth during August–September. Transplant sturdy seedlings after 25–35 days into fertile, well-drained soil.',
    image_url: '/images/seeds/cabbage.svg',
    sort_order: 29
  },
  {
    handle: 'rainy-cauliflower-phool-gobhi-10g',
    name: 'Cauliflower (Phool Gobhi) – Rainy/Early',
    local_name: 'Phool Gobhi · Rainy Season',
    season: 'Rainy',
    is_kit: 0,
    weight_label: '10 g',
    weight_grams: 10,
    price_inr: 69,
    compare_at_inr: 85,
    stock: 95,
    sowing_period: 'August–September',
    sowing_depth: '0.5 cm (Nursery)',
    germination_days: '5–10 days',
    harvest_days: '60–90 days after transplanting',
    sowing_method: 'Nursery Transplanting (25–35 days)',
    short_summary: 'Early Cauliflower (Phool Gobhi) seeds producing compact curds from August–September nurseries.',
    description: 'Raise nursery seedlings during August–September at 0.5 cm depth and transplant after 25–35 days. Harvest compact curds in approximately 60–90 days after transplanting.',
    growing_guide: 'Start nursery seedlings during August–September at 0.5 cm depth; transplant after 25–35 days with proper spacing and balanced organic nutrition.',
    image_url: '/images/seeds/cauliflower.jpg',
    sort_order: 30
  },
  {
    handle: 'rainy-onion-pyaz-50g',
    name: 'Onion (Pyaz) – Kharif',
    local_name: 'Pyaz · Rainy (Kharif) Season',
    season: 'Rainy',
    is_kit: 0,
    weight_label: '50 g',
    weight_grams: 50,
    price_inr: 85,
    compare_at_inr: 110,
    stock: 90,
    sowing_period: 'June (Kharif Nursery)',
    sowing_depth: '0.5–1 cm (Nursery)',
    germination_days: '5–10 days',
    harvest_days: '90–120 days after transplanting',
    sowing_method: 'Nursery Transplanting (40–50 days)',
    short_summary: 'Kharif Onion (Pyaz) seeds for June nursery raising and monsoon cultivation.',
    description: 'Raise nursery seedlings during June for the Kharif season and transplant healthy seedlings after approximately 40–50 days. Harvesting takes around 90–120 days after transplanting.',
    growing_guide: 'Raise seedlings in raised nursery beds during June to prevent waterlogging. Transplant after 40–50 days into sandy loam soil.',
    image_url: '/images/seeds/onion.jpg',
    sort_order: 31
  },

  # 3. WINTER SEASON SEEDS (13)
  {
    handle: 'winter-radish-mooli-50g',
    name: 'Radish (Mooli)',
    local_name: 'Mooli · Winter Season',
    season: 'Winter',
    is_kit: 0,
    weight_label: '50 g',
    weight_grams: 50,
    price_inr: 59,
    compare_at_inr: 75,
    stock: 130,
    sowing_period: 'September–October',
    sowing_depth: '1–1.5 cm',
    germination_days: '5–10 days',
    harvest_days: '45–60 days',
    sowing_method: 'Direct Sowing',
    short_summary: 'Crisp, fast-growing winter Radish (Mooli) seeds ready to harvest in 45–60 days.',
    description: 'Directly sow seeds at 1–1.5 cm depth during September–October. Harvest roots in approximately 45–60 days.',
    growing_guide: 'Dig soil 20–25 cm deep so roots grow straight and tender. Direct sow at 1–1.5 cm depth during September–October and thin seedlings for optimal root size.',
    image_url: '/images/seeds/radish.svg',
    sort_order: 40
  },
  {
    handle: 'winter-carrot-gajar-50g',
    name: 'Carrot (Gajar)',
    local_name: 'Gajar · Winter Season',
    season: 'Winter',
    is_kit: 0,
    weight_label: '50 g',
    weight_grams: 50,
    price_inr: 69,
    compare_at_inr: 89,
    stock: 115,
    sowing_period: 'September–October',
    sowing_depth: '0.5–1 cm',
    germination_days: '7–14 days',
    harvest_days: '75–100 days',
    sowing_method: 'Direct Sowing',
    short_summary: 'Sweet winter Carrot (Gajar) seeds for deep, stone-free containers and garden beds.',
    description: 'Directly sow seeds at 0.5–1 cm depth during September–October in loose, stone-free soil. Harvesting takes approximately 75–100 days.',
    growing_guide: 'Prepare fine, stone-free sandy loam soil. Sow shallowly at 0.5–1 cm depth and keep topsoil consistently moist during the 7–14 day germination window.',
    image_url: '/images/seeds/carrot.svg',
    sort_order: 41
  },
  {
    handle: 'winter-coriander-dhania-50g',
    name: 'Coriander (Dhania)',
    local_name: 'Dhania · Winter Season',
    season: 'Winter',
    is_kit: 0,
    weight_label: '50 g',
    weight_grams: 50,
    price_inr: 55,
    compare_at_inr: 70,
    stock: 150,
    sowing_period: 'October–November',
    sowing_depth: '1–1.5 cm',
    germination_days: '7–14 days',
    harvest_days: '30–45 days',
    sowing_method: 'Lightly Crush & Direct Sow',
    short_summary: 'Aromatic kitchen garden Coriander (Dhania) seeds for continuous fresh leaf harvests.',
    description: 'Lightly crush seeds into two halves and sow at 1–1.5 cm depth during October–November. Fresh leaves are ready in approximately 30–45 days.',
    growing_guide: 'Gently rub/crush round coriander seeds into two halves before sowing at 1–1.5 cm depth. Keep soil moist for 7–14 days until seedlings emerge.',
    image_url: '/images/seeds/coriander.svg',
    sort_order: 42
  },
  {
    handle: 'winter-palak-spinach-50g',
    name: 'Palak (Spinach)',
    local_name: 'Palak · Winter Season',
    season: 'Winter',
    is_kit: 0,
    weight_label: '50 g',
    weight_grams: 50,
    price_inr: 55,
    compare_at_inr: 70,
    stock: 140,
    sowing_period: 'September–November',
    sowing_depth: '1–2 cm',
    germination_days: '5–10 days',
    harvest_days: '30–45 days',
    sowing_method: 'Direct Sowing',
    short_summary: 'Nutrient-rich Palak (Spinach) seeds suited for pots, grow bags, and multi-cut harvests.',
    description: 'Directly sow seeds at 1–2 cm depth during September–November. Tender leaves can be harvested in approximately 30–45 days.',
    growing_guide: 'Direct sow at 1–2 cm depth in compost-rich soil during September–November. Cut outer tender leaves at 30–45 days to allow subsequent flushes.',
    image_url: '/images/seeds/palak.svg',
    sort_order: 43
  },
  {
    handle: 'winter-peas-matar-50g',
    name: 'Peas (Matar)',
    local_name: 'Matar · Winter Season',
    season: 'Winter',
    is_kit: 0,
    weight_label: '50 g',
    weight_grams: 50,
    price_inr: 75,
    compare_at_inr: 95,
    stock: 110,
    sowing_period: 'October–November',
    sowing_depth: '3–5 cm',
    germination_days: '5–10 days',
    harvest_days: '60–90 days',
    sowing_method: 'Direct Sowing',
    short_summary: 'Sweet winter Peas (Matar) seeds delivering plump green pods in 60–90 days.',
    description: 'Directly sow seeds at 3–5 cm depth during October–November. Provide support to climbing varieties; harvest green pods in approximately 60–90 days.',
    growing_guide: 'Direct sow large pea seeds at 3–5 cm depth during October–November. Install light stakes or twine for climbing support.',
    image_url: '/images/seeds/peas.svg',
    sort_order: 44
  },
  {
    handle: 'winter-kasuri-methi-50g',
    name: 'Kasuri Methi',
    local_name: 'Kasuri Methi · Winter Season',
    season: 'Winter',
    is_kit: 0,
    weight_label: '50 g',
    weight_grams: 50,
    price_inr: 59,
    compare_at_inr: 75,
    stock: 120,
    sowing_period: 'September–November',
    sowing_depth: '1–1.5 cm',
    germination_days: '5–10 days',
    harvest_days: '35–45 days',
    sowing_method: 'Direct Sowing',
    short_summary: 'Fragrant Kasuri Methi seeds for fresh winter greens and aromatic home-dried leaves.',
    description: 'Directly sow seeds at 1–1.5 cm depth during September–November. First cutting can be taken in approximately 35–45 days.',
    growing_guide: 'Sow evenly at 1–1.5 cm depth in sunny pots or raised beds during September–November. Harvest first tender cuttings in 35–45 days.',
    image_url: '/images/seeds/kasuri-methi.svg',
    sort_order: 45
  },
  {
    handle: 'winter-beetroot-chukandar-50g',
    name: 'Beetroot (Chukandar)',
    local_name: 'Chukandar · Winter Season',
    season: 'Winter',
    is_kit: 0,
    weight_label: '50 g',
    weight_grams: 50,
    price_inr: 69,
    compare_at_inr: 85,
    stock: 100,
    sowing_period: 'October–November',
    sowing_depth: '1.5–2 cm',
    germination_days: '5–10 days',
    harvest_days: '60–90 days',
    sowing_method: 'Direct Sowing',
    short_summary: 'Deep-crimson winter Beetroot (Chukandar) seeds for healthy home-grown roots.',
    description: 'Directly sow seeds at 1.5–2 cm depth during October–November. Harvest roots in approximately 60–90 days.',
    growing_guide: 'Direct sow at 1.5–2 cm depth in loose, well-drained soil during October–November. Thin emerging clusters to allow rounded root expansion.',
    image_url: '/images/seeds/beetroot.svg',
    sort_order: 46
  },
  {
    handle: 'winter-turnip-shalgam-20g',
    name: 'Turnip (Shalgam)',
    local_name: 'Shalgam · Winter Season',
    season: 'Winter',
    is_kit: 0,
    weight_label: '20 g',
    weight_grams: 20,
    price_inr: 59,
    compare_at_inr: 75,
    stock: 95,
    sowing_period: 'September–November',
    sowing_depth: '1–1.5 cm',
    germination_days: '5–10 days',
    harvest_days: '45–60 days',
    sowing_method: 'Direct Sowing',
    short_summary: 'Tender winter Turnip (Shalgam) seeds ready for harvesting in just 45–60 days.',
    description: 'Directly sow seeds at 1–1.5 cm depth during September–November. Harvest tender roots in approximately 45–60 days.',
    growing_guide: 'Sow directly at 1–1.5 cm depth in fertile sandy loam soil. Maintain even moisture so roots stay mild and crisp.',
    image_url: '/images/seeds/turnip.svg',
    sort_order: 47
  },
  {
    handle: 'winter-tomato-10g',
    name: 'Tomato',
    local_name: 'Tamatar · Winter Season',
    season: 'Winter',
    is_kit: 0,
    weight_label: '10 g',
    weight_grams: 10,
    price_inr: 69,
    compare_at_inr: 89,
    stock: 135,
    sowing_period: 'October–November',
    sowing_depth: '0.5 cm (Nursery)',
    germination_days: '5–10 days',
    harvest_days: '60–90 days after transplanting',
    sowing_method: 'Nursery Transplanting (25–30 days)',
    short_summary: 'High-germination winter Tomato seeds for terrace grow bags and home kitchen gardens.',
    description: 'Raise nursery seedlings during October–November at approximately 0.5 cm depth and transplant after 25–30 days. First harvesting starts in approximately 60–90 days after transplanting.',
    growing_guide: 'Raise nursery seedlings at 0.5 cm depth in October–November. Transplant after 25–30 days into sunny beds or large pots with stakes for support.',
    image_url: '/images/seeds/tomato.svg',
    sort_order: 48
  },
  {
    handle: 'winter-chilli-mirch-10g',
    name: 'Chilli (Mirch)',
    local_name: 'Mirch · Winter Season',
    season: 'Winter',
    is_kit: 0,
    weight_label: '10 g',
    weight_grams: 10,
    price_inr: 65,
    compare_at_inr: 80,
    stock: 125,
    sowing_period: 'October–November',
    sowing_depth: '0.5 cm (Nursery)',
    germination_days: '5–10 days',
    harvest_days: '60–90 days after transplanting',
    sowing_method: 'Nursery Transplanting (30–40 days)',
    short_summary: 'Prolific home-garden Chilli (Mirch) seeds suitable for containers and raised beds.',
    description: 'Raise nursery seedlings during October–November at approximately 0.5 cm depth and transplant healthy seedlings after 30–40 days. First harvesting starts in approximately 60–90 days after transplanting.',
    growing_guide: 'Start seedlings in a nursery at 0.5 cm depth during October–November; transplant healthy seedlings after 30–40 days and water moderately.',
    image_url: '/images/seeds/chilli.svg',
    sort_order: 49
  },
  {
    handle: 'winter-cabbage-patta-gobhi-10g',
    name: 'Cabbage (Patta Gobhi) – Winter',
    local_name: 'Patta Gobhi · Winter Season',
    season: 'Winter',
    is_kit: 0,
    weight_label: '10 g',
    weight_grams: 10,
    price_inr: 65,
    compare_at_inr: 80,
    stock: 105,
    sowing_period: 'August–September (for Winter)',
    sowing_depth: '0.5 cm (Nursery)',
    germination_days: '5–10 days',
    harvest_days: '60–100 days after transplanting',
    sowing_method: 'Nursery Transplanting (25–35 days)',
    short_summary: 'Winter Cabbage (Patta Gobhi) seeds yielding firm, compact heads.',
    description: 'Raise nursery seedlings during August–September and transplant after 25–35 days. Harvest firm, compact heads in approximately 60–100 days after transplanting.',
    growing_guide: 'Raise nursery seedlings during August–September and transplant after 25–35 days into compost-enriched beds with adequate plant spacing.',
    image_url: '/images/seeds/cabbage.svg',
    sort_order: 50
  },
  {
    handle: 'winter-cauliflower-phool-gobhi-10g',
    name: 'Cauliflower (Phool Gobhi) – Winter',
    local_name: 'Phool Gobhi · Winter Season',
    season: 'Winter',
    is_kit: 0,
    weight_label: '10 g',
    weight_grams: 10,
    price_inr: 69,
    compare_at_inr: 85,
    stock: 105,
    sowing_period: 'August–September (for Winter)',
    sowing_depth: '0.5 cm (Nursery)',
    germination_days: '5–10 days',
    harvest_days: '60–90 days after transplanting',
    sowing_method: 'Nursery Transplanting (25–35 days)',
    short_summary: 'Winter Cauliflower (Phool Gobhi) seeds producing crisp, compact white curds.',
    description: 'Raise nursery seedlings during August–September and transplant after 25–35 days. Harvest compact white curds in approximately 60–90 days after transplanting.',
    growing_guide: 'Raise nursery seedlings during August–September and transplant after 25–35 days. Keep nutrition balanced with FYM and vermicompost.',
    image_url: '/images/seeds/cauliflower.jpg',
    sort_order: 51
  },
  {
    handle: 'winter-onion-pyaz-50g',
    name: 'Onion (Pyaz) – Rabi',
    local_name: 'Pyaz · Winter (Rabi) Season',
    season: 'Winter',
    is_kit: 0,
    weight_label: '50 g',
    weight_grams: 50,
    price_inr: 85,
    compare_at_inr: 110,
    stock: 100,
    sowing_period: 'October–November (Rabi Nursery)',
    sowing_depth: '0.5–1 cm (Nursery)',
    germination_days: '5–10 days',
    harvest_days: '90–120 days after transplanting',
    sowing_method: 'Nursery Transplanting (40–50 days)',
    short_summary: 'Rabi season Onion (Pyaz) seeds for October–November nursery sowing and storage bulbs.',
    description: 'Raise nursery seedlings during October–November for the Rabi season and transplant after approximately 40–50 days. Harvesting takes around 90–120 days after transplanting.',
    growing_guide: 'Sow in October–November nursery beds and transplant healthy seedlings after 40–50 days into loose, well-drained soil.',
    image_url: '/images/seeds/onion.jpg',
    sort_order: 52
  }
]

existing_products = run_sql("SELECT COUNT(*) FROM products;").strip.to_i
if existing_products == 0
  # Auto-populate each kit's structured variety breakdown from its matching season packets
  products.each do |p|
    if p[:is_kit] == 1
      kit_items = products
        .select { |item| item[:is_kit] == 0 && item[:season] == p[:season] }
        .map do |item|
          {
            handle: item[:handle],
            name: item[:name],
            weight_label: item[:weight_label],
            sowing_period: item[:sowing_period],
            sowing_depth: item[:sowing_depth],
            harvest_days: item[:harvest_days],
            sowing_method: item[:sowing_method],
            description: item[:description],
            image_url: item[:image_url]
          }
        end
      p[:kit_contents_json] = JSON.generate(kit_items)
      p[:highlights_json] = JSON.generate(p[:highlights] || [])
    else
      p[:kit_contents_json] = '[]'
      p[:highlights_json] = JSON.generate([
        "Packet Weight: #{p[:weight_label]}",
        "Recommended Sowing: #{p[:sowing_period]}",
        "Harvest Timeline: #{p[:harvest_days]}",
        'Direct expert support via phone & email included'
      ])
    end

    run_sql(<<~SQL)
      INSERT INTO products (
        handle, name, local_name, season, is_kit, weight_label, weight_grams,
        price_inr, compare_at_inr, stock, sowing_period, sowing_depth,
        germination_days, harvest_days, sowing_method, short_summary,
        description, growing_guide, kit_contents_json, highlights_json, image_url, sort_order
      ) VALUES (
        #{sql_escape(p[:handle])}, #{sql_escape(p[:name])}, #{sql_escape(p[:local_name])},
        #{sql_escape(p[:season])}, #{p[:is_kit]}, #{sql_escape(p[:weight_label])}, #{p[:weight_grams]},
        #{p[:price_inr]}, #{sql_escape(p[:compare_at_inr])}, #{p[:stock]},
        #{sql_escape(p[:sowing_period])}, #{sql_escape(p[:sowing_depth])},
        #{sql_escape(p[:germination_days])}, #{sql_escape(p[:harvest_days])},
        #{sql_escape(p[:sowing_method])}, #{sql_escape(p[:short_summary])},
        #{sql_escape(p[:description])}, #{sql_escape(p[:growing_guide])},
        #{sql_escape(p[:kit_contents_json])}, #{sql_escape(p[:highlights_json])},
        #{sql_escape(p[:image_url])}, #{p[:sort_order]}
      );
    SQL
  end
end

# Replace FAQs with the 25 PDF FAQs ("Kitchen Gardening – Frequently Asked Questions (FAQs) with Simple Answers")
faqs = [
  # A. Basic Knowledge and Garden Preparation
  { num: 1, code: 'A', cat: 'A. Basic Knowledge and Garden Preparation', q: 'What is a kitchen garden, and how can I start one?', bullets: [
    'A kitchen garden is a small area where vegetables are grown for family use.',
    'Select a sunny place near your home.',
    'Prepare the soil, add compost and sow seasonal vegetable seeds.'
  ]},
  { num: 2, code: 'A', cat: 'A. Basic Knowledge and Garden Preparation', q: 'How much space is required for a kitchen garden?', bullets: [
    'Even 50–100 or 100-250 square metres of land is sufficient to start.',
    'Pots, buckets and grow bags can also be used.',
    'Start with 4–5 vegetables and increase gradually.'
  ]},
  { num: 3, code: 'A', cat: 'A. Basic Knowledge and Garden Preparation', q: 'Which vegetables should I grow according to the season?', bullets: [
    'Winter: Radish, carrot, peas, spinach, coriander, cabbage and cauliflower.',
    'Summer: Okra, cucumber, bottle gourd, bitter gourd and pumpkin.',
    'Rainy season: Okra, chilli, brinjal and gourds, according to local conditions.'
  ]},
  { num: 4, code: 'A', cat: 'A. Basic Knowledge and Garden Preparation', q: 'How should I prepare the soil before sowing?', bullets: [
    'Dig the soil 20-25 cm deep and remove stones, weeds and unwanted roots.',
    'Mix 2-3 kg well-decomposed FYM per square metre.',
    'Make raised beds for proper drainage.'
  ]},
  { num: 5, code: 'A', cat: 'A. Basic Knowledge and Garden Preparation', q: 'How can I identify good soil for vegetable growing?', bullets: [
    'Loose, fertile and well-drained soil is ideal.',
    'Sandy loam soil is suitable for most vegetables.',
    'Soil should hold some moisture but should not remain waterlogged.'
  ]},

  # B. Seeds and Sowing
  { num: 6, code: 'B', cat: 'B. Seeds and Sowing', q: 'How can I select good-quality seeds?', bullets: [
    'Purchase seeds from a trusted agricultural shop.',
    'Check the variety, expiry date and germination information.',
    'Select healthy seeds suitable for your local season.'
  ]},
  { num: 7, code: 'B', cat: 'B. Seeds and Sowing', q: 'Should I sow seeds directly or prepare seedlings in a nursery?', bullets: [
    'Radish, carrot, spinach, peas, okra and gourds can be directly sown.',
    'Tomato, chilli, brinjal, cabbage, cauliflower and broccoli are generally raised in nurseries.',
    'Transplant healthy seedlings into the prepared beds.'
  ]},
  { num: 8, code: 'B', cat: 'B. Seeds and Sowing', q: 'How deep should vegetable seeds be sown?', bullets: [
    'Small seeds (carrot, coriander): 0.5–1.5 cm.',
    'Medium seeds (radish, spinach): 1–2 cm.',
    'Large seeds (peas, beans, gourds): 2–5 cm.',
    'Avoid sowing seeds too deeply.'
  ]},
  { num: 9, code: 'B', cat: 'B. Seeds and Sowing', q: 'How many days do vegetable seeds take to germinate?', bullets: [
    'Most vegetable seeds germinate within 5-10 days.',
    'Some seeds, such as carrot and coriander, may take 7–14 days.',
    'Keep the soil moist until germination.'
  ]},
  { num: 10, code: 'B', cat: 'B. Seeds and Sowing', q: 'What should I do if seeds do not germinate?', bullets: [
    'Check whether the soil is too dry or waterlogged.',
    'Avoid sowing seeds too deeply.',
    'Use fresh, healthy seeds and resow if necessary.'
  ]},
  { num: 11, code: 'B', cat: 'B. Seeds and Sowing', q: 'How much distance should I maintain between plants?', bullets: [
    'Maintain the recommended distance between rows and plants.',
    'Small leafy vegetables need less space.',
    'Gourds and spreading vegetables need more space.',
    'Proper spacing allows sunlight and air to reach plants.'
  ]},

  # C. Water and Manure Management
  { num: 12, code: 'C', cat: 'C. Water and Manure Management', q: 'How often should I water vegetable plants?', bullets: [
    'Water gently after sowing.',
    'Water whenever the upper soil becomes dry.',
    'Give more attention during flowering and fruiting.',
    'Early morning is the best time for irrigation.'
  ]},
  { num: 13, code: 'C', cat: 'C. Water and Manure Management', q: 'How can I identify whether plants need water?', bullets: [
    'Dry soil and drooping leaves indicate water shortage.',
    'Yellowing leaves and continuously wet soil may indicate excess water or root problems.',
    'Check soil moisture before watering.'
  ]},
  { num: 14, code: 'C', cat: 'C. Water and Manure Management', q: 'Which manure and fertilizers should I use?', bullets: [
    'Use well-decomposed FYM or compost before sowing.',
    'Add vermicompost to improve soil fertility.',
    'Use chemical fertilizers only as recommended through soil testing or local agricultural advice.'
  ]},
  { num: 15, code: 'C', cat: 'C. Water and Manure Management', q: 'What is vermicompost, and how much should I apply?', bullets: [
    'Vermicompost is organic manure prepared with the help of earthworms.',
    'Mix approximately 0.5-1 kg/square metre before planting.',
    'Add 100-200 g around established vegetable plants when required.'
  ]},
  { num: 16, code: 'C', cat: 'C. Water and Manure Management', q: 'Can I use cow dung and kitchen waste in my garden?', bullets: [
    'Yes, use well-decomposed cow dung manure.',
    'Convert vegetable peels and other suitable kitchen waste into compost.',
    'Do not apply fresh cow dung directly to plants.',
    'Avoid oily, salty and cooked food waste in compost.'
  ]},

  # D. Plant Protection and Harvesting
  { num: 17, code: 'D', cat: 'D. Plant Protection and Harvesting', q: 'How can I protect vegetables from insects and diseases?', bullets: [
    'Inspect plants regularly.',
    'Remove infected leaves and damaged plant parts.',
    'Neem-based products can help manage certain pests.',
    'Seek advice from the local agriculture officer for serious infestations.'
  ]},
  { num: 18, code: 'D', cat: 'D. Plant Protection and Harvesting', q: 'Why are my vegetable plants turning yellow or not producing fruits?', bullets: [
    'Yellow leaves may indicate excess water, nutrient deficiency or disease.',
    'Poor flowering may be due to insufficient sunlight or excess nitrogen.',
    'Provide proper sunlight, balanced nutrition and irrigation.',
    'Check plants regularly for insects and diseases.'
  ]},
  { num: 19, code: 'D', cat: 'D. Plant Protection and Harvesting', q: 'When should I harvest vegetables?', bullets: [
    'Harvest vegetables when they reach the proper size and tender stage.',
    'Pick leafy vegetables when leaves are fresh and tender.',
    'Harvest gourds, cucumber, okra and beans regularly.',
    'Avoid leaving fruits on plants for too long.'
  ]},
  { num: 20, code: 'D', cat: 'D. Plant Protection and Harvesting', q: 'How can I save seeds for the next season?', bullets: [
    'Select healthy, fully mature vegetables from healthy plants.',
    'Extract, clean and dry seeds thoroughly.',
    'Store in labelled, airtight containers in a cool, dry place.'
  ]},
  { num: 21, code: 'D', cat: 'D. Plant Protection and Harvesting', q: 'Which vegetables require support or climbing structures?', bullets: [
    'Gourds, cucumber, bitter gourd, bottle gourd and ridge gourd require support.',
    'Use bamboo sticks, wooden poles, ropes or trellises for climbing plants.'
  ]},
  { num: 22, code: 'D', cat: 'D. Plant Protection and Harvesting', q: 'Can I grow two or more vegetables in the same garden?', bullets: [
    'Yes, grow different vegetables together using suitable spacing.',
    'Combine compatible crops such as radish, spinach and coriander.',
    'Practise crop rotation to maintain soil health and reduce pest problems.'
  ]},
  { num: 23, code: 'D', cat: 'D. Plant Protection and Harvesting', q: 'How can I protect plants from extreme heat, cold and heavy rainfall?', bullets: [
    'Heat: Use mulching and provide temporary shade.',
    'Cold: Cover plants with protective nets or suitable crop covers.',
    'Heavy rainfall: Use raised beds and proper drainage to prevent waterlogging.'
  ]},
  { num: 24, code: 'D', cat: 'D. Plant Protection and Harvesting', q: 'How can I prepare organic compost at home?', bullets: [
    'Collect vegetable peels, dry leaves and other biodegradable kitchen waste.',
    'Layer green waste with dry leaves or soil in a compost bin.',
    'Maintain moisture and allow decomposition until dark, crumbly compost forms.'
  ]},
  { num: 25, code: 'D', cat: 'D. Plant Protection and Harvesting', q: 'How can I control weeds without chemical weed killers?', bullets: [
    'Remove weeds manually or using a hand hoe.',
    'Apply organic mulch to suppress weed growth.',
    'Remove weeds regularly before they produce seeds.'
  ]}
]

existing_faqs = run_sql("SELECT COUNT(*) FROM faqs;").strip.to_i
if existing_faqs == 0
  faqs.each do |f|
    run_sql(<<~SQL)
      INSERT INTO faqs (faq_number, category_code, category_title, question, bullets_json)
      VALUES (#{f[:num]}, #{sql_escape(f[:code])}, #{sql_escape(f[:cat])}, #{sql_escape(f[:q])}, #{sql_escape(JSON.generate(f[:bullets]))});
    SQL
  end
end

puts "Initialized SQLite DB at #{DB_PATH} with #{run_sql('SELECT COUNT(*) FROM products;').strip} products and #{run_sql('SELECT COUNT(*) FROM faqs;').strip} FAQs."
