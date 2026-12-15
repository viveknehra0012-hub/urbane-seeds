#!/usr/bin/env ruby
# frozen_string_literal: true

require 'csv'
require 'json'
require 'open3'

DB_PATH = File.expand_path('../db/urbane_seeds.sqlite3', __dir__)
OUT_CSV = File.expand_path('urbane-seeds-shopify-products.csv', __dir__)

stdout, stderr, status = Open3.capture3('sqlite3', '-json', DB_PATH, 'SELECT * FROM products WHERE active = 1 ORDER BY sort_order ASC, id ASC;')
raise stderr unless status.success?
products = JSON.parse(stdout)

CSV.open(OUT_CSV, 'w', headers: true) do |csv|
  csv << [
    'Handle', 'Title', 'Body (HTML)', 'Vendor', 'Product Category', 'Type', 'Tags',
    'Published', 'Option1 Name', 'Option1 Value', 'Variant SKU', 'Variant Grams',
    'Variant Inventory Tracker', 'Variant Inventory Qty', 'Variant Inventory Policy',
    'Variant Fulfillment Service', 'Variant Price', 'Variant Compare At Price',
    'Variant Requires Shipping', 'Variant Taxable', 'Image Src', 'Image Alt Text',
    'SEO Title', 'SEO Description', 'Status'
  ]
  products.each do |p|
    kit_contents = begin
      JSON.parse(p['kit_contents_json'].to_s.empty? ? '[]' : p['kit_contents_json'])
    rescue StandardError
      []
    end
    kit_html = if kit_contents.any?
      rows = kit_contents.map do |kc|
        "<tr><td><strong>#{kc['name']}</strong></td><td>#{kc['weight_label']}</td><td>#{kc['sowing_period']}</td><td>#{kc['sowing_depth']}</td><td>#{kc['harvest_days']}</td></tr>"
      end.join
      "<h4>Included Seed Varieties (#{kit_contents.size})</h4>" \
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
      p['handle'], p['name'], body_html, 'Urbane Krishi Private Limited',
      'Home & Garden > Plants > Seeds', p['is_kit'].to_i == 1 ? 'Seed Kit' : "#{p['season']} Seeds",
      tags, 'TRUE', 'Packet Size', p['weight_label'], sku, p['weight_grams'],
      'shopify', p['stock'], 'deny', 'manual', p['price_inr'], p['compare_at_inr'] || '',
      'TRUE', 'FALSE', p['image_url'], "#{p['name']} - Urbane Seeds",
      "#{p['name']} (#{p['weight_label']}) | Urbane Seeds", p['short_summary'], 'active'
    ]
  end
end

puts "Generated #{OUT_CSV} with #{products.size} products."
