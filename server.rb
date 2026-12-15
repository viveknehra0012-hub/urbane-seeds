#!/usr/bin/env ruby
# frozen_string_literal: true

require 'webrick'
require 'json'
require 'openssl'
require 'securerandom'
require 'base64'
require 'csv'
require 'open3'
require 'net/http'
require 'uri'
require 'fileutils'

ROOT_DIR    = File.expand_path(__dir__)
PUBLIC_DIR  = File.join(ROOT_DIR, 'public')
UPLOADS_DIR = File.join(PUBLIC_DIR, 'uploads')
DB_PATH     = File.join(ROOT_DIR, 'db', 'urbane_seeds.sqlite3')
SECRET_PATH = File.join(ROOT_DIR, 'db', '.session_secret')
PORT        = (ENV['PORT'] || 8080).to_i

FileUtils.mkdir_p(UPLOADS_DIR)

unless File.exist?(DB_PATH)
  system('ruby', File.join(ROOT_DIR, 'db', 'init_db.rb'))
end

SESSION_SECRET = if File.exist?(SECRET_PATH)
                   File.read(SECRET_PATH).strip
                 else
                   secret = SecureRandom.hex(32)
                   File.write(SECRET_PATH, secret)
                   secret
                 end

MIME_TYPES = {
  '.html' => 'text/html; charset=utf-8',
  '.css'  => 'text/css; charset=utf-8',
  '.js'   => 'application/javascript; charset=utf-8',
  '.json' => 'application/json; charset=utf-8',
  '.svg'  => 'image/svg+xml',
  '.png'  => 'image/png',
  '.jpg'  => 'image/jpeg',
  '.jpeg' => 'image/jpeg',
  '.webp' => 'image/webp',
  '.csv'  => 'text/csv; charset=utf-8'
}.freeze

def sql_escape(val)
  return 'NULL' if val.nil?
  return val.to_s if val.is_a?(Integer) || val.is_a?(Float)
  "'#{val.to_s.gsub("'", "''")}'"
end

def db_query(sql)
  stdout, stderr, status = Open3.capture3('sqlite3', '-json', DB_PATH, stdin_data: sql)
  raise "DB query error: #{stderr}" unless status.success?
  return [] if stdout.strip.empty?
  JSON.parse(stdout)
end

def db_exec(sql)
  stdout, stderr, status = Open3.capture3('sqlite3', DB_PATH, stdin_data: sql)
  raise "DB exec error: #{stderr}" unless status.success?
  stdout
end

def secure_compare(a, b)
  return false unless a.is_a?(String) && b.is_a?(String) && a.bytesize == b.bytesize

  res = 0
  a.bytes.zip(b.bytes) { |x, y| res |= x ^ y }
  res == 0
end

def hash_password(password, salt = SecureRandom.hex(16))
  digest = OpenSSL::PKCS5.pbkdf2_hmac(password, salt, 20_000, 32, OpenSSL::Digest::SHA256.new).unpack1('H*')
  "#{salt}:#{digest}"
end

def verify_password(password, stored_hash)
  salt, expected = stored_hash.to_s.split(':', 2)
  return false unless salt && expected
  actual = OpenSSL::PKCS5.pbkdf2_hmac(password, salt, 20_000, 32, OpenSSL::Digest::SHA256.new).unpack1('H*')
  secure_compare(actual, expected)
end

def sign_session(payload_hash)
  payload = Base64.urlsafe_encode64(JSON.generate(payload_hash), padding: false)
  sig = OpenSSL::HMAC.hexdigest('SHA256', SESSION_SECRET, payload)
  "#{payload}.#{sig}"
end

def verify_session(token)
  return nil if token.nil? || token.empty?
  payload, sig = token.split('.', 2)
  return nil unless payload && sig
  expected = OpenSSL::HMAC.hexdigest('SHA256', SESSION_SECRET, payload)
  return nil unless secure_compare(sig, expected)
  data = JSON.parse(Base64.urlsafe_decode64(payload))
  return nil if data['exp'].to_i < Time.now.to_i
  data
rescue StandardError
  nil
end

def current_admin(req)
  cookie = req.cookies.find { |c| c.name == 'urbane_admin_session' }
  return nil unless cookie
  data = verify_session(cookie.value)
  return nil unless data && data['uid']
  rows = db_query("SELECT id, email, name, role FROM users WHERE id = #{data['uid'].to_i} LIMIT 1;")
  rows.first
end

def json_response(res, status_code, body)
  res.status = status_code
  res['Content-Type'] = 'application/json; charset=utf-8'
  res['Cache-Control'] = 'no-store'
  res.body = JSON.generate(body)
end

def parse_json_body(req)
  return {} if req.body.nil? || req.body.strip.empty?
  JSON.parse(req.body)
rescue JSON::ParserError
  nil
end

def load_settings_hash
  rows = db_query('SELECT key, value FROM settings;')
  rows.each_with_object({}) { |r, h| h[r['key']] = r['value'] }
end

def public_settings_hash
  all = load_settings_hash
  all.reject { |k, _| k == 'shopify_storefront_token' }
end

def slugify(text)
  text.to_s.downcase.gsub(/[^a-z0-9]+/, '-').gsub(/\A-+|-+\z/, '')
end

def enrich_product(p)
  kit_contents = begin
    JSON.parse(p['kit_contents_json'].to_s.empty? ? '[]' : p['kit_contents_json'])
  rescue StandardError
    []
  end
  highlights = begin
    JSON.parse(p['highlights_json'].to_s.empty? ? '[]' : p['highlights_json'])
  rescue StandardError
    []
  end
  p.merge('kit_contents' => kit_contents, 'highlights' => highlights)
end

def build_shopify_csv
  products = db_query('SELECT * FROM products WHERE active = 1 ORDER BY sort_order ASC, id ASC;').map { |p| enrich_product(p) }
  CSV.generate(headers: true) do |csv|
    csv << [
      'Handle', 'Title', 'Body (HTML)', 'Vendor', 'Product Category', 'Type', 'Tags',
      'Published', 'Option1 Name', 'Option1 Value', 'Variant SKU', 'Variant Grams',
      'Variant Inventory Tracker', 'Variant Inventory Qty', 'Variant Inventory Policy',
      'Variant Fulfillment Service', 'Variant Price', 'Variant Compare At Price',
      'Variant Requires Shipping', 'Variant Taxable', 'Image Src', 'Image Alt Text',
      'SEO Title', 'SEO Description', 'Status'
    ]
    products.each do |p|
      kit_html = if p['kit_contents'].any?
        rows = p['kit_contents'].map do |kc|
          "<tr><td><strong>#{kc['name']}</strong></td><td>#{kc['weight_label']}</td><td>#{kc['sowing_period']}</td><td>#{kc['sowing_depth']}</td><td>#{kc['harvest_days']}</td></tr>"
        end.join
        "<h4>Included Seed Varieties (#{p['kit_contents'].size})</h4>" \
        "<table><thead><tr><th>Variety</th><th>Weight</th><th>Sowing</th><th>Depth</th><th>Harvest</th></tr></thead><tbody>#{rows}</tbody></table>"
      else
        ''
      end
      body_html = "<p><strong>#{p['short_summary']}</strong></p>" \
                  "<p>#{p['description']}</p>" \
                  "#{kit_html}" \
                  "<ul>" \
                  "<li><strong>Season:</strong> #{p['season']}</li>" \
                  "<li><strong>Recommended Sowing Period:</strong> #{p['sowing_period']}</li>" \
                  "<li><strong>Sowing Depth:</strong> #{p['sowing_depth']}</li>" \
                  "<li><strong>Germination:</strong> #{p['germination_days']}</li>" \
                  "<li><strong>Harvesting:</strong> #{p['harvest_days']}</li>" \
                  "<li><strong>Method:</strong> #{p['sowing_method']}</li>" \
                  "</ul>" \
                  "<p><em>Growing Guide:</em><br>#{p['growing_guide'].to_s.gsub("\n", '<br>')}</p>"
      sku = "US-#{p['season'][0..2].upcase}-#{p['id'].to_s.rjust(3, '0')}"
      tags = [p['season'], p['is_kit'].to_i == 1 ? 'Seed Kit' : 'Vegetable Seeds', 'Kitchen Garden', 'Urbane Seeds'].join(', ')
      csv << [
        p['handle'],
        p['name'],
        body_html,
        'Urbane Krishi Private Limited',
        'Home & Garden > Plants > Seeds',
        p['is_kit'].to_i == 1 ? 'Seed Kit' : "#{p['season']} Seeds",
        tags,
        'TRUE',
        'Packet Size',
        p['weight_label'],
        sku,
        p['weight_grams'],
        'shopify',
        p['stock'],
        'deny',
        'manual',
        p['price_inr'],
        p['compare_at_inr'] || '',
        'TRUE',
        'FALSE',
        p['image_url'],
        "#{p['name']} - Urbane Seeds",
        "#{p['name']} (#{p['weight_label']}) | Urbane Seeds",
        p['short_summary'],
        'active'
      ]
    end
  end
end

def create_shopify_checkout(settings, line_items)
  domain = settings['shopify_store_domain'].to_s.strip
  token  = settings['shopify_storefront_token'].to_s.strip
  return nil if domain.empty? || token.empty?

  lines = line_items.map do |item|
    gid = item[:shopify_variant_gid].to_s.strip
    return nil if gid.empty?
    { quantity: item[:quantity], merchandiseId: gid }
  end

  uri = URI("https://#{domain}/api/2024-10/graphql.json")
  query = <<~GQL
    mutation cartCreate($input: CartInput!) {
      cartCreate(input: $input) {
        cart { id checkoutUrl }
        userErrors { field message }
      }
    }
  GQL

  http = Net::HTTP.new(uri.host, uri.port)
  http.use_ssl = true
  req = Net::HTTP::Post.new(uri.request_uri)
  req['Content-Type'] = 'application/json'
  req['X-Shopify-Storefront-Access-Token'] = token
  req.body = JSON.generate({ query: query, variables: { input: { lines: lines } } })
  resp = http.request(req)
  data = JSON.parse(resp.body)
  data.dig('data', 'cartCreate', 'cart', 'checkoutUrl')
rescue StandardError
  nil
end

def handle_request(req, res)
  path = req.path
  method = req.request_method

  begin
    # --- PUBLIC API ---
    if path == '/api/health' && method == 'GET'
      json_response(res, 200, { ok: true, service: 'urbane-seeds' })

    elsif path == '/api/bootstrap' && method == 'GET'
      products = db_query('SELECT * FROM products WHERE active = 1 ORDER BY sort_order ASC, id ASC;').map { |p| enrich_product(p) }
      faqs = db_query('SELECT * FROM faqs ORDER BY faq_number ASC;').map do |f|
        f.merge('bullets' => JSON.parse(f['bullets_json']))
      end
      admin = current_admin(req)
      json_response(res, 200, {
        settings: public_settings_hash,
        products: products,
        faqs: faqs,
        admin: admin
      })

    elsif path == '/api/products' && method == 'GET'
      season = req.query['season'].to_s.strip
      q = req.query['q'].to_s.strip
      clauses = ['active = 1']
      clauses << "season = #{sql_escape(season)}" unless season.empty? || season == 'All'
      unless q.empty?
        like = sql_escape("%#{q}%")
        clauses << "(name LIKE #{like} OR local_name LIKE #{like} OR short_summary LIKE #{like})"
      end
      products = db_query("SELECT * FROM products WHERE #{clauses.join(' AND ')} ORDER BY sort_order ASC, id ASC;").map { |p| enrich_product(p) }
      json_response(res, 200, { products: products })

    elsif path == '/api/payments/razorpay-order' && method == 'POST'
      body = parse_json_body(req)
      return json_response(res, 400, { error: 'Invalid JSON' }) unless body
      amount_inr = body['amount_inr'].to_i
      return json_response(res, 400, { error: 'Amount must be positive' }) if amount_inr <= 0
      settings = load_settings_hash
      json_response(res, 200, {
        order_id: "order_#{SecureRandom.hex(7)}",
        amount_paise: amount_inr * 100,
        currency: 'INR',
        key_id: settings['razorpay_key_id'],
        mode: settings['razorpay_mode']
      })

    elsif path == '/api/orders' && method == 'POST'
      body = parse_json_body(req)
      return json_response(res, 400, { error: 'Invalid JSON' }) unless body

      items = body['items']
      return json_response(res, 400, { error: 'Cart is empty' }) unless items.is_a?(Array) && !items.empty?

      required_fields = %w[customer_name customer_email customer_phone shipping_address city state pincode payment_method]
      missing = required_fields.select { |f| body[f].to_s.strip.empty? }
      return json_response(res, 400, { error: "Missing required fields: #{missing.join(', ')}" }) unless missing.empty?

      resolved_items = []
      subtotal_inr = 0

      items.each do |entry|
        pid = entry['product_id'].to_i
        qty = entry['quantity'].to_i
        return json_response(res, 400, { error: 'Invalid item quantity' }) if pid <= 0 || qty <= 0

        prod = db_query("SELECT * FROM products WHERE id = #{pid} AND active = 1 LIMIT 1;").first
        return json_response(res, 404, { error: "Product ##{pid} not found" }) unless prod
        return json_response(res, 409, { error: "Insufficient stock for #{prod['name']}" }) if prod['stock'].to_i < qty

        line_total = prod['price_inr'].to_i * qty
        subtotal_inr += line_total
        resolved_items << {
          product_id: prod['id'].to_i,
          product_name: prod['name'],
          season: prod['season'],
          weight_label: prod['weight_label'],
          unit_price_inr: prod['price_inr'].to_i,
          quantity: qty,
          line_total_inr: line_total,
          shopify_variant_gid: prod['shopify_variant_gid']
        }
      end

      settings = load_settings_hash
      free_threshold = settings['free_shipping_threshold'].to_i
      shipping_fee   = settings['shipping_fee'].to_i
      shipping_inr   = subtotal_inr >= free_threshold ? 0 : shipping_fee
      total_inr      = subtotal_inr + shipping_inr

      payment_method = body['payment_method'].to_s.strip
      payment_status = payment_method == 'Cash on Delivery' ? 'COD Pending' : 'Paid'
      payment_ref    = body['payment_reference'].to_s.strip
      payment_ref    = "PAY-#{SecureRandom.hex(5).upcase}" if payment_ref.empty? && payment_status == 'Paid'

      shopify_url = nil
      if payment_method == 'Shopify Checkout' && settings['shopify_checkout_enabled'] == 'true'
        shopify_url = create_shopify_checkout(settings, resolved_items)
        payment_status = 'Redirected to Shopify' if shopify_url
      end

      order_number = "US-#{Time.now.strftime('%Y%m%d')}-#{SecureRandom.hex(2).upcase}"

      tx_sql = +"BEGIN IMMEDIATE;\n"
      tx_sql << <<~SQL
        INSERT INTO orders (
          order_number, customer_name, customer_email, customer_phone,
          shipping_address, city, state, pincode,
          subtotal_inr, shipping_inr, total_inr,
          payment_method, payment_status, payment_reference, notes
        ) VALUES (
          #{sql_escape(order_number)}, #{sql_escape(body['customer_name'].to_s.strip)},
          #{sql_escape(body['customer_email'].to_s.strip)}, #{sql_escape(body['customer_phone'].to_s.strip)},
          #{sql_escape(body['shipping_address'].to_s.strip)}, #{sql_escape(body['city'].to_s.strip)},
          #{sql_escape(body['state'].to_s.strip)}, #{sql_escape(body['pincode'].to_s.strip)},
          #{subtotal_inr}, #{shipping_inr}, #{total_inr},
          #{sql_escape(payment_method)}, #{sql_escape(payment_status)}, #{sql_escape(payment_ref)},
          #{sql_escape(body['notes'].to_s.strip)}
        );
      SQL

      resolved_items.each do |li|
        tx_sql << <<~SQL
          INSERT INTO order_items (order_id, product_id, product_name, season, weight_label, unit_price_inr, quantity, line_total_inr)
          SELECT id, #{li[:product_id]}, #{sql_escape(li[:product_name])},
                 #{sql_escape(li[:season])}, #{sql_escape(li[:weight_label])},
                 #{li[:unit_price_inr]}, #{li[:quantity]}, #{li[:line_total_inr]}
          FROM orders WHERE order_number = #{sql_escape(order_number)};
          UPDATE products SET stock = MAX(0, stock - #{li[:quantity]}), updated_at = datetime('now') WHERE id = #{li[:product_id]};
        SQL
      end
      tx_sql << "COMMIT;\n"

      db_exec(tx_sql)
      order_row = db_query("SELECT * FROM orders WHERE order_number = #{sql_escape(order_number)} LIMIT 1;").first

      json_response(res, 201, {
        order: order_row.merge('items' => resolved_items),
        shopify_checkout_url: shopify_url
      })

    # --- ADMIN AUTH ---
    elsif path == '/api/admin/login' && method == 'POST'
      body = parse_json_body(req)
      return json_response(res, 400, { error: 'Invalid JSON' }) unless body
      email = body['email'].to_s.strip.downcase
      pass  = body['password'].to_s

      user = db_query("SELECT * FROM users WHERE lower(email) = #{sql_escape(email)} LIMIT 1;").first
      unless user && verify_password(pass, user['password_hash'])
        return json_response(res, 401, { error: 'Invalid email or password' })
      end

      token = sign_session({ 'uid' => user['id'].to_i, 'exp' => Time.now.to_i + 86_400 * 7 })
      res['Set-Cookie'] = "urbane_admin_session=#{token}; Path=/; Max-Age=604800; HttpOnly; SameSite=Lax"

      json_response(res, 200, {
        admin: { 'id' => user['id'], 'email' => user['email'], 'name' => user['name'], 'role' => user['role'] }
      })

    elsif path == '/api/admin/logout' && method == 'POST'
      res['Set-Cookie'] = 'urbane_admin_session=; Path=/; Max-Age=0; HttpOnly; SameSite=Lax'
      json_response(res, 200, { ok: true })

    elsif path == '/api/admin/me' && method == 'GET'
      admin = current_admin(req)
      return json_response(res, 401, { error: 'Unauthorized' }) unless admin
      json_response(res, 200, { admin: admin })

    # --- PROTECTED ADMIN ENDPOINTS ---
    elsif path.start_with?('/api/admin/')
      admin = current_admin(req)
      return json_response(res, 401, { error: 'Admin authentication required' }) unless admin

      if path == '/api/admin/products' && method == 'GET'
        products = db_query('SELECT * FROM products ORDER BY sort_order ASC, id ASC;')
        json_response(res, 200, { products: products })

      elsif path == '/api/admin/products' && method == 'POST'
        body = parse_json_body(req)
        return json_response(res, 400, { error: 'Invalid JSON' }) unless body
        name = body['name'].to_s.strip
        return json_response(res, 400, { error: 'Product name is required' }) if name.empty?

        season = body['season'].to_s.strip
        season = 'Summer' if season.empty?
        handle_base = slugify("#{season}-#{name}-#{body['weight_label']}")
        handle = "#{handle_base}-#{SecureRandom.hex(2)}"
        image_url = body['image_url'].to_s.strip
        image_url = '/images/seeds/kit-summer.jpg' if image_url.empty?

        db_exec(<<~SQL)
          INSERT INTO products (
            handle, name, local_name, season, is_kit, weight_label, weight_grams,
            price_inr, compare_at_inr, stock, sowing_period, sowing_depth,
            germination_days, harvest_days, sowing_method, short_summary,
            description, growing_guide, image_url, shopify_variant_gid, active, sort_order
          ) VALUES (
            #{sql_escape(handle)}, #{sql_escape(name)}, #{sql_escape(body['local_name'].to_s.strip)},
            #{sql_escape(season)}, #{body['is_kit'].to_i}, #{sql_escape(body['weight_label'].to_s.strip)},
            #{body['weight_grams'].to_i > 0 ? body['weight_grams'].to_i : 25},
            #{body['price_inr'].to_i > 0 ? body['price_inr'].to_i : 65},
            #{body['compare_at_inr'].to_i > 0 ? body['compare_at_inr'].to_i : 'NULL'},
            #{body['stock'].to_i},
            #{sql_escape(body['sowing_period'].to_s.strip)}, #{sql_escape(body['sowing_depth'].to_s.strip)},
            #{sql_escape(body['germination_days'].to_s.strip)}, #{sql_escape(body['harvest_days'].to_s.strip)},
            #{sql_escape(body['sowing_method'].to_s.strip)}, #{sql_escape(body['short_summary'].to_s.strip)},
            #{sql_escape(body['description'].to_s.strip)}, #{sql_escape(body['growing_guide'].to_s.strip)},
            #{sql_escape(image_url)}, #{sql_escape(body['shopify_variant_gid'].to_s.strip)},
            #{body.key?('active') ? (body['active'] ? 1 : 0) : 1},
            #{body['sort_order'].to_i}
          );
        SQL
        created = db_query("SELECT * FROM products WHERE handle = #{sql_escape(handle)} LIMIT 1;").first
        json_response(res, 201, { product: created })

      elsif path =~ %r{\A/api/admin/products/(\d+)\z} && method == 'PUT'
        pid = Regexp.last_match(1).to_i
        existing = db_query("SELECT * FROM products WHERE id = #{pid} LIMIT 1;").first
        return json_response(res, 404, { error: 'Product not found' }) unless existing
        body = parse_json_body(req)
        return json_response(res, 400, { error: 'Invalid JSON' }) unless body

        db_exec(<<~SQL)
          UPDATE products SET
            name = #{sql_escape(body.fetch('name', existing['name']).to_s.strip)},
            local_name = #{sql_escape(body.fetch('local_name', existing['local_name']).to_s.strip)},
            season = #{sql_escape(body.fetch('season', existing['season']).to_s.strip)},
            is_kit = #{body.fetch('is_kit', existing['is_kit']).to_i},
            weight_label = #{sql_escape(body.fetch('weight_label', existing['weight_label']).to_s.strip)},
            weight_grams = #{body.fetch('weight_grams', existing['weight_grams']).to_i},
            price_inr = #{body.fetch('price_inr', existing['price_inr']).to_i},
            compare_at_inr = #{body['compare_at_inr'].to_i > 0 ? body['compare_at_inr'].to_i : 'NULL'},
            stock = #{body.fetch('stock', existing['stock']).to_i},
            sowing_period = #{sql_escape(body.fetch('sowing_period', existing['sowing_period']).to_s.strip)},
            sowing_depth = #{sql_escape(body.fetch('sowing_depth', existing['sowing_depth']).to_s.strip)},
            germination_days = #{sql_escape(body.fetch('germination_days', existing['germination_days']).to_s.strip)},
            harvest_days = #{sql_escape(body.fetch('harvest_days', existing['harvest_days']).to_s.strip)},
            sowing_method = #{sql_escape(body.fetch('sowing_method', existing['sowing_method']).to_s.strip)},
            short_summary = #{sql_escape(body.fetch('short_summary', existing['short_summary']).to_s.strip)},
            description = #{sql_escape(body.fetch('description', existing['description']).to_s.strip)},
            growing_guide = #{sql_escape(body.fetch('growing_guide', existing['growing_guide']).to_s.strip)},
            image_url = #{sql_escape(body.fetch('image_url', existing['image_url']).to_s.strip)},
            shopify_variant_gid = #{sql_escape(body.fetch('shopify_variant_gid', existing['shopify_variant_gid']).to_s.strip)},
            active = #{body.key?('active') ? (body['active'] && body['active'] != 0 ? 1 : 0) : existing['active'].to_i},
            updated_at = datetime('now')
          WHERE id = #{pid};
        SQL
        updated = db_query("SELECT * FROM products WHERE id = #{pid} LIMIT 1;").first
        json_response(res, 200, { product: updated })

      elsif path =~ %r{\A/api/admin/products/(\d+)\z} && method == 'DELETE'
        pid = Regexp.last_match(1).to_i
        db_exec("DELETE FROM products WHERE id = #{pid};")
        json_response(res, 200, { deleted: pid })

      elsif path == '/api/admin/orders' && method == 'GET'
        orders = db_query('SELECT * FROM orders ORDER BY id DESC;')
        items_by_order = db_query('SELECT * FROM order_items ORDER BY id ASC;').group_by { |i| i['order_id'] }
        enriched = orders.map { |o| o.merge('items' => items_by_order[o['id']] || []) }
        json_response(res, 200, { orders: enriched })

      elsif path =~ %r{\A/api/admin/orders/(\d+)\z} && method == 'PUT'
        oid = Regexp.last_match(1).to_i
        body = parse_json_body(req)
        return json_response(res, 400, { error: 'Invalid JSON' }) unless body
        existing = db_query("SELECT * FROM orders WHERE id = #{oid} LIMIT 1;").first
        return json_response(res, 404, { error: 'Order not found' }) unless existing

        p_status = body.fetch('payment_status', existing['payment_status']).to_s
        f_status = body.fetch('fulfillment_status', existing['fulfillment_status']).to_s
        db_exec("UPDATE orders SET payment_status = #{sql_escape(p_status)}, fulfillment_status = #{sql_escape(f_status)} WHERE id = #{oid};")
        updated = db_query("SELECT * FROM orders WHERE id = #{oid} LIMIT 1;").first
        json_response(res, 200, { order: updated })

      elsif path == '/api/admin/settings' && method == 'GET'
        json_response(res, 200, { settings: load_settings_hash })

      elsif path == '/api/admin/settings' && method == 'PUT'
        body = parse_json_body(req)
        return json_response(res, 400, { error: 'Invalid JSON' }) unless body
        body.each do |k, v|
          next unless k.is_a?(String) && k =~ /\A[a-z0-9_]+\z/
          db_exec("INSERT INTO settings (key, value) VALUES (#{sql_escape(k)}, #{sql_escape(v.to_s)}) ON CONFLICT(key) DO UPDATE SET value = excluded.value;")
        end
        json_response(res, 200, { settings: load_settings_hash })

      elsif path == '/api/admin/password' && method == 'POST'
        body = parse_json_body(req)
        return json_response(res, 400, { error: 'Invalid JSON' }) unless body
        new_pass = body['new_password'].to_s
        return json_response(res, 400, { error: 'Password must be at least 8 characters' }) if new_pass.length < 8
        db_exec("UPDATE users SET password_hash = #{sql_escape(hash_password(new_pass))} WHERE id = #{admin['id'].to_i};")
        json_response(res, 200, { ok: true })

      elsif path == '/api/admin/upload' && method == 'POST'
        body = parse_json_body(req)
        return json_response(res, 400, { error: 'Invalid JSON' }) unless body
        data_url = body['dataUrl'].to_s
        unless data_url =~ %r{\Adata:image/(png|jpeg|jpg|webp|svg\+xml);base64,([A-Za-z0-9+/=\s]+)\z}
          return json_response(res, 400, { error: 'Unsupported image format. Use PNG, JPG, WebP, or SVG.' })
        end
        ext = Regexp.last_match(1)
        ext = 'svg' if ext == 'svg+xml'
        ext = 'jpg' if ext == 'jpeg'
        raw = Base64.decode64(Regexp.last_match(2))
        return json_response(res, 400, { error: 'Image must be smaller than 5 MB' }) if raw.bytesize > 5 * 1024 * 1024

        base = slugify(File.basename(body['filename'].to_s, '.*'))
        base = 'seed-image' if base.empty?
        fname = "#{base}-#{SecureRandom.hex(4)}.#{ext}"
        File.binwrite(File.join(UPLOADS_DIR, fname), raw)
        json_response(res, 201, { url: "/uploads/#{fname}" })

      elsif path == '/api/admin/shopify-csv' && method == 'GET'
        res.status = 200
        res['Content-Type'] = 'text/csv; charset=utf-8'
        res['Content-Disposition'] = 'attachment; filename="urbane-seeds-shopify-products.csv"'
        res.body = build_shopify_csv

      else
        json_response(res, 404, { error: 'Unknown admin endpoint' })
      end

    # --- STATIC ASSETS & SPA FALLBACK ---
    else
      clean_path = path == '/' ? '/index.html' : path
      candidate = File.expand_path(File.join(PUBLIC_DIR, clean_path))
      if candidate.start_with?(PUBLIC_DIR) && File.file?(candidate)
        ext = File.extname(candidate).downcase
        res.status = 200
        res['Content-Type'] = MIME_TYPES[ext] || 'application/octet-stream'
        res['Cache-Control'] = ext == '.html' ? 'no-store' : 'public, max-age=3600'
        res.body = File.binread(candidate)
      elsif !path.start_with?('/api/')
        index_file = File.join(PUBLIC_DIR, 'index.html')
        if File.file?(index_file)
          res.status = 200
          res['Content-Type'] = 'text/html; charset=utf-8'
          res['Cache-Control'] = 'no-store'
          res.body = File.binread(index_file)
        else
          res.status = 404
          res.body = 'Storefront index.html not found.'
        end
      else
        json_response(res, 404, { error: 'API route not found' })
      end
    end
  rescue StandardError => e
    warn "[ERROR] #{method} #{path}: #{e.class} - #{e.message}\n#{e.backtrace.first(5).join("\n")}"
    json_response(res, 500, { error: "Server error: #{e.message}" })
  end
end

server = WEBrick::HTTPServer.new(
  Port: PORT,
  BindAddress: '0.0.0.0',
  Logger: WEBrick::Log.new($stdout, WEBrick::Log::INFO),
  AccessLog: [[$stdout, WEBrick::AccessLog::COMMON_LOG_FORMAT]]
)

server.mount_proc('/') { |req, res| handle_request(req, res) }

trap('INT') { server.shutdown }
trap('TERM') { server.shutdown }

puts "Urbane Seeds server running at http://localhost:#{PORT}"
server.start
