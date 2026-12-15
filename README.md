# Urbane Seeds – Minimalist Beige & Green E-Commerce Platform

An initiative by **Urbane Krishi Private Limited** (*Urbane Seeds – A Greener Way to Grow!*).

## What Is Included

1. **Live Minimalist Storefront & Backend (`server.rb` + `public/` + `db/`)**
   - Warm linen beige (`#F6F3EC`) and botanical forest green (`#1F3D2B`) minimalist design.
   - **3 Curated Seasonal Seed Kits** (Summer, Rainy Season, Winter) + **33 Season-Wise Seed Packets** with images, packet weights, sowing period, sowing depth, germination timeline, harvest window, and step-by-step growing guides.
   - **Replaced Dropdown FAQs**: All **25 Kitchen Gardening FAQs** from the PDF grouped across Categories A–D as interactive dropdown accordions with category filters and Expand/Collapse All.
   - **Admin Portal Login & Dashboard** (`Admin` button in header or `/admin`):
     - Default credentials: `admin@urbaneseeds.in` / `UrbaneSeeds@2026` (changeable inside Admin → Payments & Shopify Setup).
     - Add, edit, and delete seed kits/packets, upload new seed images, manage stock & INR pricing.
     - View customer orders and update payment/fulfillment status.
     - Configure Razorpay Key ID & mode, UPI ID, Cash on Delivery, shipping thresholds, and Shopify Storefront API checkout integration.
   - **Payments & Checkout**: Supports UPI, Razorpay (Cards/Netbanking/Wallets), Cash on Delivery, and optional Shopify Storefront Checkout redirect.

2. **Shopify OS 2.0 Liquid Theme (`shopify-theme/`)**
   - Ready to zip (`zip -r urbane-seeds-shopify-theme.zip shopify-theme/*`) and upload under **Shopify Admin → Online Store → Themes → Add theme → Upload zip file**.
   - Includes Beige & Green color settings, Home Hero, Seasonal Collection Grid, About Us & USPs, all 25 Dropdown FAQs (`sections/faq-dropdowns.liquid`), and Agricultural Resources.

3. **Shopify Product Import CSV (`shopify-import/urbane-seeds-shopify-products.csv`)**
   - Upload under **Shopify Admin → Products → Import** to populate all 36 products with HTML descriptions, weights, SKUs, and tags. You can also export an updated CSV anytime directly from the Admin Portal (`Export Shopify CSV`).

## Running Locally

```bash
cd /Users/viveknehra/.gemini/antigravity/scratch/urbane-seeds
ruby server.rb
```

Then open `http://localhost:8080`.
