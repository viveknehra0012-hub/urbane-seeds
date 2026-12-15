(() => {
  'use strict';

  const state = {
    settings: {},
    products: [],
    faqs: [],
    admin: null,
    staticMode: false,
    activeSeason: 'All',
    activeExplorerKitSeason: 'Summer',
    searchQuery: '',
    activeFaqCategory: 'ALL',
    allFaqsExpanded: false,
    cart: JSON.parse(localStorage.getItem('urbane_cart') || '[]'),
    drawerView: 'cart', // 'cart' | 'checkout' | 'receipt'
    selectedPayment: 'UPI',
    lastOrder: null,
    adminTab: 'products', // 'products' | 'orders' | 'settings'
    adminProducts: [],
    adminOrders: [],
    adminSettings: {},
    editingProduct: null // null | object
  };

  const $ = (sel, root = document) => root.querySelector(sel);
  const $$ = (sel, root = document) => Array.from(root.querySelectorAll(sel));

  function esc(str) {
    return String(str ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function assetUrl(url) {
    const s = String(url || '').trim();
    if (!s) return 'images/seeds/okra.jpg';
    if (/^(https?:|data:|blob:)/i.test(s)) return s;
    return s.replace(/^\/+/, '');
  }

  function showToast(msg) {
    const el = $('#toastBanner');
    el.textContent = msg;
    el.classList.remove('hidden');
    clearTimeout(showToast._timer);
    showToast._timer = setTimeout(() => el.classList.add('hidden'), 3200);
  }

  async function api(url, options = {}) {
    const res = await fetch(url, {
      credentials: 'same-origin',
      headers: { 'Content-Type': 'application/json', ...(options.headers || {}) },
      ...options
    });
    const contentType = res.headers.get('content-type') || '';
    const data = contentType.includes('application/json') ? await res.json() : await res.text();
    if (!res.ok) {
      throw new Error((data && data.error) || `Request failed (${res.status})`);
    }
    return data;
  }

  function currency(amount) {
    const sym = state.settings.currency_symbol || '₹';
    return `${sym}${Number(amount || 0).toLocaleString('en-IN')}`;
  }

  function saveCart() {
    localStorage.setItem('urbane_cart', JSON.stringify(state.cart));
    updateCartBadge();
  }

  function updateCartBadge() {
    const count = state.cart.reduce((sum, item) => sum + item.quantity, 0);
    $('#cartCount').textContent = count;
  }

  function addToCart(productId, qty = 1) {
    const product = state.products.find(p => Number(p.id) === Number(productId));
    if (!product) return;
    if (Number(product.stock) <= 0) {
      showToast('This item is currently out of stock.');
      return;
    }
    const existing = state.cart.find(c => Number(c.product_id) === Number(productId));
    if (existing) {
      existing.quantity = Math.min(Number(product.stock), existing.quantity + qty);
    } else {
      state.cart.push({ product_id: Number(product.id), quantity: Math.min(Number(product.stock), qty) });
    }
    saveCart();
    showToast(`Added ${product.name} to your bag.`);
  }

  function applySettingsToDom() {
    const s = state.settings;
    const threshold = s.free_shipping_threshold || 499;
    $('#announcementText').textContent = `Free shipping above ${currency(threshold)} · Direct access to agricultural experts · ${s.tagline || 'Urbane Seeds – A Greener Way to Grow!'}`;
    $('#shopifyModeBadge').textContent = s.shopify_checkout_enabled === 'true'
      ? `Shopify Checkout Connected (${s.shopify_store_domain || 'Configured'})`
      : 'Shopify-Ready Storefront';
    $('#expertEmailDisplay').textContent = s.support_email || 'experts@urbaneseeds.in';
    $('#expertPhoneDisplay').textContent = s.support_phone || '+91 98110 42026';
    $('#footerEmail').textContent = s.support_email || 'experts@urbaneseeds.in';
    $('#footerPhone').textContent = s.support_phone || '+91 98110 42026';
  }

  function renderKits() {
    const kits = state.products.filter(p => Number(p.is_kit) === 1);
    const grid = $('#kitsGrid');
    grid.innerHTML = kits.map(kit => {
      const contents = kit.kit_contents || [];
      const previewChips = contents.slice(0, 5);
      const extraCount = Math.max(0, contents.length - previewChips.length);
      const savings = kit.compare_at_inr ? Number(kit.compare_at_inr) - Number(kit.price_inr) : 0;

      return `
        <article class="kit-card">
          <div class="kit-media" data-open-product="${kit.id}">
            <img src="${esc(assetUrl(kit.image_url))}" alt="${esc(kit.name)}" loading="lazy">
            <span class="kit-count-badge">${contents.length || 'Curated'} Varieties · ${esc(kit.weight_label.split(' ')[0])} g</span>
            ${savings > 0 ? `<span class="kit-save-badge">Save ${currency(savings)}</span>` : ''}
          </div>
          <div class="kit-body">
            <span class="season-pill season-${esc(kit.season)}">${esc(kit.season)} · Sow ${esc(kit.sowing_period)}</span>
            <h3 data-open-product="${kit.id}">${esc(kit.name)}</h3>
            <p class="kit-subtitle">${esc(kit.local_name || kit.short_summary)}</p>
            <div class="kit-chip-list">
              ${previewChips.map(c => `<span class="kit-chip">${esc(c.name.replace(/\s*\(.*?\)/, ''))} · ${esc(c.weight_label)}</span>`).join('')}
              ${extraCount > 0 ? `<button type="button" class="kit-chip kit-chip-more" data-inspect-kit="${esc(kit.season)}">+${extraCount} more</button>` : ''}
            </div>
            <div class="kit-perks">
              <span>✓ Sowing Guide Included</span>
              <span>✓ Expert Support</span>
            </div>
            <div class="kit-footer">
              <div class="price-row">
                <span class="price-now">${currency(kit.price_inr)}</span>
                ${kit.compare_at_inr ? `<span class="price-compare">${currency(kit.compare_at_inr)}</span>` : ''}
              </div>
              <div class="card-actions">
                <button type="button" class="btn btn-outline btn-sm" data-open-product="${kit.id}">Full Kit Details</button>
                <button type="button" class="btn btn-primary btn-sm" data-add-cart="${kit.id}">Add Kit</button>
              </div>
            </div>
          </div>
        </article>
      `;
    }).join('');
  }

  function renderKitExplorer() {
    const kits = state.products.filter(p => Number(p.is_kit) === 1);
    if (!kits.length) return;

    let activeKit = kits.find(k => k.season === state.activeExplorerKitSeason) || kits[0];
    state.activeExplorerKitSeason = activeKit.season;

    $('#kitExplorerTabs').innerHTML = kits.map(k => `
      <button type="button" class="tab-btn ${k.season === activeKit.season ? 'active' : ''}" data-explorer-season="${esc(k.season)}">
        ${esc(k.season)} Kit (${(k.kit_contents || []).length})
      </button>
    `).join('');

    const contents = activeKit.kit_contents || [];
    $('#kitExplorerMeta').innerHTML = `
      <div>
        <strong style="color:var(--green-deep);">${esc(activeKit.name)}</strong> ·
        Recommended Sowing: <strong>${esc(activeKit.sowing_period)}</strong> ·
        Total Weight: <strong>${esc(activeKit.weight_label)}</strong>
      </div>
      <div style="display:flex;gap:0.6rem;align-items:center;">
        <strong style="color:var(--green-deep);font-size:1rem;">${currency(activeKit.price_inr)}</strong>
        <button type="button" class="btn btn-primary btn-sm" data-add-cart="${activeKit.id}">Add Complete ${esc(activeKit.season)} Kit</button>
      </div>
    `;

    $('#kitVarietiesGrid').innerHTML = contents.map(item => {
      const linked = state.products.find(p => p.handle === item.handle);
      const clickAttr = linked ? `data-open-product="${linked.id}"` : `data-open-product="${activeKit.id}"`;
      return `
        <button type="button" class="kit-variety-tile" ${clickAttr}>
          <img src="${esc(assetUrl(item.image_url))}" alt="${esc(item.name)}" loading="lazy">
          <div>
            <strong>${esc(item.name)}</strong>
            <small>Sow: ${esc(item.sowing_period)} · Depth: ${esc(item.sowing_depth)}</small>
            <span class="kit-variety-weight">${esc(item.weight_label)} · ${esc(item.harvest_days)}</span>
          </div>
        </button>
      `;
    }).join('');

    $$('[data-explorer-season]', $('#kitExplorerTabs')).forEach(btn => {
      btn.onclick = () => {
        state.activeExplorerKitSeason = btn.dataset.explorerSeason;
        renderKitExplorer();
      };
    });
  }

  function renderCatalog() {
    const notes = {
      All: '<strong>All Individual Seed Packets (33):</strong> Browse every season-specific vegetable variety across Summer, Rainy, and Winter—or switch to Seed Kits.',
      Kit: '<strong>Curated Seed Kits (3):</strong> Complete seasonal assortments with individually sealed packets, step-by-step growing guides, and expert support.',
      Summer: '<strong>Summer Season Seeds (8) · Recommended sowing period: February–March.</strong> Direct-sown gourds, okra, cucumber, squash, and French beans.',
      Rainy: '<strong>Rainy Season Seeds (12) · Recommended sowing period: June–September</strong>, depending on the crop (Kharif direct sow & nursery crops).',
      Winter: '<strong>Winter Season Seeds (13) · Recommended sowing period: September–November.</strong> Roots, leafy greens, peas, tomatoes, chillies, and Rabi crops.'
    };
    $('#seasonNote').innerHTML = notes[state.activeSeason] || notes.All;

    const q = state.searchQuery.trim().toLowerCase();
    const filtered = state.products.filter(p => {
      if (state.activeSeason === 'All' && !q && Number(p.is_kit) === 1) return false;
      if (state.activeSeason === 'Kit' && Number(p.is_kit) !== 1) return false;
      if (['Summer', 'Rainy', 'Winter'].includes(state.activeSeason)) {
        if (p.season !== state.activeSeason || Number(p.is_kit) === 1) return false;
      }
      if (q) {
        const hay = `${p.name} ${p.local_name} ${p.season} ${p.short_summary}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });

    const grid = $('#productGrid');
    if (filtered.length === 0) {
      grid.innerHTML = `<div style="grid-column:1/-1;padding:2rem;text-align:center;color:var(--ink-muted);background:var(--bg-card);border:1px solid var(--border);border-radius:var(--radius);">No seed packets matched your filter. Try clearing the search or choosing "All Packets".</div>`;
      return;
    }

    grid.innerHTML = filtered.map(p => `
      <article class="product-card">
        <div class="product-media" data-open-product="${p.id}">
          <img src="${esc(assetUrl(p.image_url))}" alt="${esc(p.name)}" loading="lazy">
          <span class="weight-chip">${esc(p.weight_label)}</span>
        </div>
        <div class="product-body">
          <span class="season-pill season-${esc(p.season)}">${esc(p.season)}</span>
          <h3 class="product-title" data-open-product="${p.id}">${esc(p.name)}</h3>
          <div class="product-sowing">Sow: ${esc(p.sowing_period)} · Depth: ${esc(p.sowing_depth)}</div>
          <p class="product-summary">${esc(p.short_summary)}</p>
          <div class="product-footer">
            <div class="price-row">
              <span class="price-now">${currency(p.price_inr)}</span>
              ${p.compare_at_inr ? `<span class="price-compare">${currency(p.compare_at_inr)}</span>` : ''}
            </div>
            <div class="card-actions">
              <button type="button" class="btn btn-outline btn-sm" data-open-product="${p.id}">Info</button>
              <button type="button" class="btn btn-primary btn-sm" data-add-cart="${p.id}" ${Number(p.stock) <= 0 ? 'disabled' : ''}>
                ${Number(p.stock) <= 0 ? 'Sold Out' : 'Add'}
              </button>
            </div>
          </div>
        </div>
      </article>
    `).join('');
  }

  function renderFaqs() {
    const filtered = state.activeFaqCategory === 'ALL'
      ? state.faqs
      : state.faqs.filter(f => f.category_code === state.activeFaqCategory);

    const grouped = {};
    filtered.forEach(f => {
      if (!grouped[f.category_title]) grouped[f.category_title] = [];
      grouped[f.category_title].push(f);
    });

    const container = $('#faqAccordionList');
    container.innerHTML = Object.entries(grouped).map(([catTitle, items]) => `
      <h3 class="faq-group-heading">${esc(catTitle)}</h3>
      ${items.map(f => `
        <details class="faq-item" ${state.allFaqsExpanded ? 'open' : ''}>
          <summary class="faq-question">
            <span>${f.faq_number}. ${esc(f.question)}</span>
            <span class="faq-chevron" aria-hidden="true">
              <svg viewBox="0 0 20 20" width="14" height="14" fill="none" stroke="currentColor" stroke-width="2">
                <path d="M5 7.5l5 5 5-5" stroke-linecap="round" stroke-linejoin="round"/>
              </svg>
            </span>
          </summary>
          <div class="faq-answer">
            <ul>
              ${(f.bullets || []).map(b => `<li>${esc(b)}</li>`).join('')}
            </ul>
          </div>
        </details>
      `).join('')}
    `).join('');

    $('#toggleAllFaqsBtn').textContent = state.allFaqsExpanded ? 'Collapse All' : 'Expand All';
  }

  function openProductModal(productId) {
    const p = state.products.find(item => Number(item.id) === Number(productId));
    if (!p) return;

    let qty = 1;
    const isKit = Number(p.is_kit) === 1;
    const contents = p.kit_contents || [];
    const highlights = p.highlights || [];

    const rightPanelHtml = isKit
      ? `
        <div class="spec-grid">
          <div class="spec-box"><small>Recommended Sowing</small><strong>${esc(p.sowing_period)}</strong></div>
          <div class="spec-box"><small>Included Varieties</small><strong>${contents.length} Separate Packets</strong></div>
          <div class="spec-box"><small>Net Seed Weight</small><strong>${esc(p.weight_label)}</strong></div>
          <div class="spec-box"><small>Harvest Window</small><strong>${esc(p.harvest_days)}</strong></div>
        </div>
        <p class="eyebrow" style="margin-bottom:0.25rem;">Included Seed Packets (${contents.length} Varieties)</p>
        <div class="modal-kit-list">
          ${contents.map(item => {
            const linked = state.products.find(x => x.handle === item.handle);
            return `
              <div class="modal-kit-row">
                <img src="${esc(assetUrl(item.image_url))}" alt="${esc(item.name)}">
                <div>
                  <strong>${esc(item.name)} · <span style="color:var(--brand-blue);">${esc(item.weight_label)}</span></strong>
                  <small>Sow: ${esc(item.sowing_period)} (${esc(item.sowing_depth)}) · Harvest: ${esc(item.harvest_days)}</small>
                </div>
                ${linked ? `<button type="button" class="btn btn-outline btn-sm" data-open-product="${linked.id}">View</button>` : ''}
              </div>
            `;
          }).join('')}
        </div>
        <p class="eyebrow" style="margin-bottom:0.25rem;">Kit Sowing &amp; Care Steps</p>
        <div class="guide-box">${esc(p.growing_guide)}</div>
      `
      : `
        <div class="spec-grid">
          <div class="spec-box"><small>Sowing Period</small><strong>${esc(p.sowing_period)}</strong></div>
          <div class="spec-box"><small>Sowing Depth</small><strong>${esc(p.sowing_depth)}</strong></div>
          <div class="spec-box"><small>Germination</small><strong>${esc(p.germination_days)}</strong></div>
          <div class="spec-box"><small>Harvesting</small><strong>${esc(p.harvest_days)}</strong></div>
          <div class="spec-box" style="grid-column:1/-1;"><small>Sowing Method</small><strong>${esc(p.sowing_method)}</strong></div>
        </div>
        <p class="eyebrow" style="margin-bottom:0.25rem;">Step-by-Step Growing Guide</p>
        <div class="guide-box">${esc(p.growing_guide)}</div>
      `;

    $('#productModalBody').innerHTML = `
      <div>
        <div class="modal-img-wrap">
          <img src="${esc(assetUrl(p.image_url))}" alt="${esc(p.name)}">
        </div>
        ${highlights.length ? `
          <ul class="highlights-list">
            ${highlights.map(h => `<li><span>${esc(h)}</span></li>`).join('')}
          </ul>
        ` : ''}
      </div>
      <div>
        <span class="season-pill season-${esc(p.season)}">${esc(p.season)} Season · ${esc(p.weight_label)}</span>
        <h2 id="modalProductName">${esc(p.name)}</h2>
        <p style="margin:0.35rem 0 0.75rem;color:var(--ink-muted);font-size:0.9rem;">${esc(p.local_name)}</p>
        <div class="price-row" style="margin-bottom:0.85rem;">
          <span class="price-now" style="font-size:1.4rem;">${currency(p.price_inr)}</span>
          ${p.compare_at_inr ? `<span class="price-compare">${currency(p.compare_at_inr)}</span>` : ''}
          <span style="font-size:0.8rem;color:var(--green-botanical);margin-left:auto;">${Number(p.stock) > 0 ? `${p.stock} in stock` : 'Out of stock'}</span>
        </div>
        <p style="font-size:0.91rem;color:var(--ink);margin:0 0 0.75rem;">${esc(p.description)}</p>
        ${rightPanelHtml}
        <div class="qty-buy-row">
          <div class="qty-control">
            <button type="button" id="modalQtyMinus" aria-label="Decrease quantity">-</button>
            <span id="modalQtyVal">1</span>
            <button type="button" id="modalQtyPlus" aria-label="Increase quantity">+</button>
          </div>
          <button type="button" class="btn btn-primary" id="modalAddBtn" ${Number(p.stock) <= 0 ? 'disabled' : ''}>
            ${Number(p.stock) <= 0 ? 'Currently Sold Out' : `Add to Bag · ${currency(p.price_inr)}`}
          </button>
        </div>
      </div>
    `;

    $('#modalQtyMinus').onclick = () => {
      qty = Math.max(1, qty - 1);
      $('#modalQtyVal').textContent = qty;
      $('#modalAddBtn').textContent = `Add to Bag · ${currency(p.price_inr * qty)}`;
    };
    $('#modalQtyPlus').onclick = () => {
      qty = Math.min(Math.max(1, Number(p.stock)), qty + 1);
      $('#modalQtyVal').textContent = qty;
      $('#modalAddBtn').textContent = `Add to Bag · ${currency(p.price_inr * qty)}`;
    };
    $('#modalAddBtn').onclick = () => {
      addToCart(p.id, qty);
      $('#productModalBackdrop').classList.add('hidden');
      openCartDrawer();
    };

    $('#productModalBackdrop').classList.remove('hidden');
  }

  function resolveCartItems() {
    return state.cart
      .map(c => {
        const p = state.products.find(item => Number(item.id) === Number(c.product_id));
        if (!p) return null;
        return { ...p, quantity: c.quantity, line_total: Number(p.price_inr) * c.quantity };
      })
      .filter(Boolean);
  }

  function openCartDrawer(view = 'cart') {
    $('#toastBanner').classList.add('hidden');
    state.drawerView = view;
    renderCartDrawer();
    $('#cartBackdrop').classList.remove('hidden');
  }

  function renderCartDrawer() {
    const items = resolveCartItems();
    const subtotal = items.reduce((sum, i) => sum + i.line_total, 0);
    const threshold = Number(state.settings.free_shipping_threshold || 499);
    const shippingFee = Number(state.settings.shipping_fee || 49);
    const shipping = items.length === 0 ? 0 : (subtotal >= threshold ? 0 : shippingFee);
    const total = subtotal + shipping;

    const progress = $('#shippingProgress');
    if (subtotal === 0) {
      progress.textContent = `Free shipping on kitchen garden orders above ${currency(threshold)}.`;
    } else if (subtotal >= threshold) {
      progress.textContent = 'You have unlocked FREE shipping across India!';
    } else {
      progress.textContent = `Add ${currency(threshold - subtotal)} more for FREE shipping.`;
    }

    const body = $('#cartDrawerBody');

    if (state.drawerView === 'receipt' && state.lastOrder) {
      $('#drawerTitle').textContent = 'Order Confirmed';
      const ord = state.lastOrder;
      body.innerHTML = `
        <div class="receipt-card">
          <p class="eyebrow">Thank You for Growing With Us</p>
          <h3 style="margin-bottom:0.4rem;">Order #${esc(ord.order_number)}</h3>
          <p style="font-size:0.86rem;color:var(--ink-muted);margin:0 0 0.9rem;">
            Payment Method: <strong>${esc(ord.payment_method)}</strong> · Status: <strong>${esc(ord.payment_status)}</strong><br>
            ${ord.payment_reference ? `Reference: <code>${esc(ord.payment_reference)}</code>` : ''}
          </p>
          <div style="border-top:1px solid var(--border);padding-top:0.75rem;margin-bottom:0.9rem;">
            ${(ord.items || []).map(it => `
              <div class="summary-line">
                <span>${esc(it.product_name)} × ${it.quantity}</span>
                <strong>${currency(it.line_total_inr)}</strong>
              </div>
            `).join('')}
            <div class="summary-line"><span>Shipping</span><span>${Number(ord.shipping_inr) === 0 ? 'Free' : currency(ord.shipping_inr)}</span></div>
            <div class="summary-line summary-total"><span>Total Paid</span><span>${currency(ord.total_inr)}</span></div>
          </div>
          <p style="font-size:0.82rem;color:var(--ink-muted);margin:0 0 1rem;">
            Delivering to: ${esc(ord.customer_name)}, ${esc(ord.shipping_address)}, ${esc(ord.city)}, ${esc(ord.state)} – ${esc(ord.pincode)}
          </p>
          <button type="button" class="btn btn-primary" style="width:100%;" id="receiptDoneBtn">Continue Shopping</button>
        </div>
      `;
      $('#receiptDoneBtn').onclick = () => {
        $('#cartBackdrop').classList.add('hidden');
        state.drawerView = 'cart';
      };
      return;
    }

    if (items.length === 0) {
      $('#drawerTitle').textContent = 'Shopping Bag';
      body.innerHTML = `
        <div style="text-align:center;padding:3rem 1rem;color:var(--ink-muted);">
          <p style="font-family:var(--serif);font-size:1.35rem;color:var(--green-deep);margin-bottom:0.4rem;">Your seed bag is empty</p>
          <p style="font-size:0.86rem;margin-bottom:1.25rem;">Explore our Summer, Rainy Season, and Winter Seed Kits to begin your kitchen garden.</p>
          <button type="button" class="btn btn-primary btn-sm" id="emptyBagShopBtn">Browse Seed Kits</button>
        </div>
      `;
      $('#emptyBagShopBtn').onclick = () => {
        $('#cartBackdrop').classList.add('hidden');
        $('#kits').scrollIntoView({ behavior: 'smooth' });
      };
      return;
    }

    if (state.drawerView === 'checkout') {
      $('#drawerTitle').textContent = 'Checkout & Payment';
      const s = state.settings;
      const methods = [];
      if (s.upi_enabled !== 'false') methods.push({ id: 'UPI', label: 'UPI (GPay / PhonePe / Paytm)', desc: `Pay directly to ${s.upi_id || 'urbaneseeds@icici'}` });
      if (s.card_enabled !== 'false') methods.push({ id: 'Razorpay (Card / Netbanking)', label: 'Razorpay (Card / Netbanking / Wallets)', desc: `Mode: ${(s.razorpay_mode || 'test').toUpperCase()} · Key: ${s.razorpay_key_id || 'rzp_test'}` });
      if (s.cod_enabled !== 'false') methods.push({ id: 'Cash on Delivery', label: 'Cash on Delivery (COD)', desc: 'Pay in cash or UPI upon delivery' });
      if (s.shopify_checkout_enabled === 'true') methods.push({ id: 'Shopify Checkout', label: 'Shopify Hosted Checkout', desc: `Redirects to ${s.shopify_store_domain}` });
      if (!methods.some(m => m.id === state.selectedPayment) && methods.length) {
        state.selectedPayment = methods[0].id;
      }

      body.innerHTML = `
        <button type="button" class="btn-text" id="backToBagBtn" style="margin-bottom:0.75rem;">&larr; Back to Bag (${items.length} ${items.length === 1 ? 'item' : 'items'})</button>
        <form id="checkoutForm">
          <div class="form-grid">
            <div class="form-field full">
              <label for="chkName">Full Name</label>
              <input id="chkName" name="customer_name" required placeholder="e.g. Aarav Sharma">
            </div>
            <div class="form-field">
              <label for="chkEmail">Email</label>
              <input id="chkEmail" name="customer_email" type="email" required placeholder="you@example.com">
            </div>
            <div class="form-field">
              <label for="chkPhone">Phone Number</label>
              <input id="chkPhone" name="customer_phone" required placeholder="+91 98XXXXXXXX">
            </div>
            <div class="form-field full">
              <label for="chkAddr">Delivery Address</label>
              <input id="chkAddr" name="shipping_address" required placeholder="House / Flat, Street, Locality">
            </div>
            <div class="form-field">
              <label for="chkCity">City</label>
              <input id="chkCity" name="city" required placeholder="New Delhi">
            </div>
            <div class="form-field">
              <label for="chkState">State</label>
              <input id="chkState" name="state" required placeholder="Delhi">
            </div>
            <div class="form-field full">
              <label for="chkPin">PIN Code</label>
              <input id="chkPin" name="pincode" required pattern="[0-9]{6}" placeholder="110001">
            </div>
          </div>

          <p class="eyebrow" style="margin-top:0.6rem;">Payment Setup</p>
          <div class="payment-methods">
            ${methods.map(m => `
              <label class="payment-option ${state.selectedPayment === m.id ? 'selected' : ''}">
                <input type="radio" name="payment_method" value="${esc(m.id)}" ${state.selectedPayment === m.id ? 'checked' : ''}>
                <div>
                  <strong style="display:block;font-size:0.86rem;color:var(--green-deep);">${esc(m.label)}</strong>
                  <small style="color:var(--ink-muted);font-size:0.76rem;">${esc(m.desc)}</small>
                </div>
              </label>
            `).join('')}
          </div>

          <div class="payment-box" id="paymentDetailBox"></div>

          <div class="cart-summary" style="margin-bottom:1rem;">
            <div class="summary-line"><span>Subtotal</span><span>${currency(subtotal)}</span></div>
            <div class="summary-line"><span>Shipping</span><span>${shipping === 0 ? 'Free' : currency(shipping)}</span></div>
            <div class="summary-line summary-total"><span>Payable Total</span><span>${currency(total)}</span></div>
          </div>

          <button type="submit" class="btn btn-primary" style="width:100%;" id="placeOrderBtn">
            ${state.selectedPayment === 'Cash on Delivery' ? `Place COD Order · ${currency(total)}` : `Pay ${currency(total)} & Place Order`}
          </button>
        </form>
      `;

      const updatePayBox = () => {
        const box = $('#paymentDetailBox');
        if (state.selectedPayment === 'UPI') {
          box.innerHTML = `<strong>UPI Instant Pay:</strong> Scan or pay <strong>${currency(total)}</strong> to UPI ID <code>${esc(s.upi_id || 'urbaneseeds@icici')}</code>. Optional UTR / Transaction Ref:<br><input id="upiRefInput" placeholder="e.g. UPI41928371 (auto-generated in test mode)" style="width:100%;margin-top:0.45rem;padding:0.45rem;border:1px solid var(--border-strong);border-radius:4px;">`;
        } else if (state.selectedPayment.startsWith('Razorpay')) {
          box.innerHTML = `<strong>Razorpay Gateway (${esc((s.razorpay_mode || 'test').toUpperCase())}):</strong> Authorizes cards, netbanking &amp; wallets via <code>${esc(s.razorpay_key_id || 'rzp_test')}</code>.`;
        } else if (state.selectedPayment === 'Shopify Checkout') {
          box.innerHTML = `<strong>Shopify Checkout:</strong> Creates a live Shopify Storefront cart and redirects to your Shopify checkout.`;
        } else {
          box.innerHTML = `<strong>Cash on Delivery:</strong> Pay ${currency(total)} to the courier upon delivery.`;
        }
      };
      updatePayBox();

      $$('input[name="payment_method"]', body).forEach(radio => {
        radio.onchange = () => {
          state.selectedPayment = radio.value;
          $$('.payment-option', body).forEach(opt => opt.classList.remove('selected'));
          radio.closest('.payment-option').classList.add('selected');
          $('#placeOrderBtn').textContent = state.selectedPayment === 'Cash on Delivery'
            ? `Place COD Order · ${currency(total)}`
            : `Pay ${currency(total)} & Place Order`;
          updatePayBox();
        };
      });

      $('#backToBagBtn').onclick = () => openCartDrawer('cart');

      $('#checkoutForm').onsubmit = async (e) => {
        e.preventDefault();
        const btn = $('#placeOrderBtn');
        btn.disabled = true;
        btn.textContent = 'Processing Payment...';

        try {
          const fd = new FormData(e.target);
          const payload = Object.fromEntries(fd.entries());
          payload.items = items.map(i => ({ product_id: i.id, quantity: i.quantity }));

          if (state.staticMode) {
            const ref = state.selectedPayment === 'UPI'
              ? ($('#upiRefInput')?.value?.trim() || `UPI-${Date.now().toString().slice(-6)}`)
              : (state.selectedPayment.startsWith('Razorpay') ? `DEMO_${Date.now().toString().slice(-6)}` : '');
            state.lastOrder = {
              order_number: `US-DEMO-${Date.now().toString().slice(-5)}`,
              payment_method: `${state.selectedPayment} (Preview)`,
              payment_status: state.selectedPayment === 'Cash on Delivery' ? 'Pending COD' : 'Preview Confirmed',
              payment_reference: ref,
              shipping_inr: shipping,
              total_inr: total,
              customer_name: payload.customer_name,
              shipping_address: payload.shipping_address,
              city: payload.city,
              state: payload.state,
              pincode: payload.pincode,
              items: items.map(i => ({
                product_name: i.name,
                quantity: i.quantity,
                line_total_inr: i.line_total
              }))
            };
            state.cart = [];
            saveCart();
            openCartDrawer('receipt');
            showToast(`Preview order ${state.lastOrder.order_number} created!`);
            return;
          }

          if (state.selectedPayment.startsWith('Razorpay')) {
            const rzp = await api('/api/payments/razorpay-order', {
              method: 'POST',
              body: JSON.stringify({ amount_inr: total })
            });
            payload.payment_reference = `RZP_${rzp.order_id}`;
          } else if (state.selectedPayment === 'UPI') {
            const utr = $('#upiRefInput')?.value?.trim();
            payload.payment_reference = utr || `UPI-${Date.now().toString().slice(-6)}`;
          }

          const resp = await api('/api/orders', {
            method: 'POST',
            body: JSON.stringify(payload)
          });

          state.cart = [];
          saveCart();
          state.lastOrder = resp.order;
          const boot = await api('/api/bootstrap');
          state.products = boot.products;
          renderKits();
          renderKitExplorer();
          renderCatalog();

          if (resp.shopify_checkout_url) {
            window.open(resp.shopify_checkout_url, '_blank', 'noopener');
          }
          openCartDrawer('receipt');
          showToast(`Order ${resp.order.order_number} confirmed!`);
        } catch (err) {
          showToast(err.message);
          btn.disabled = false;
          btn.textContent = `Pay ${currency(total)} & Place Order`;
        }
      };
      return;
    }

    // Default Cart View
    $('#drawerTitle').textContent = 'Shopping Bag';
    body.innerHTML = `
      <div>
        ${items.map(i => `
          <div class="cart-item">
            <img src="${esc(assetUrl(i.image_url))}" alt="${esc(i.name)}">
            <div>
              <h4>${esc(i.name)}</h4>
              <small>${esc(i.season)} · ${esc(i.weight_label)} · ${currency(i.price_inr)} each</small>
              <div class="qty-control" style="margin-top:0.45rem;transform:scale(0.9);transform-origin:left;">
                <button type="button" data-cart-dec="${i.id}">-</button>
                <span>${i.quantity}</span>
                <button type="button" data-cart-inc="${i.id}">+</button>
              </div>
            </div>
            <div style="text-align:right;">
              <strong style="color:var(--green-deep);font-size:0.92rem;">${currency(i.line_total)}</strong>
              <button type="button" class="btn-text" data-cart-rem="${i.id}" style="display:block;font-size:0.75rem;margin-top:0.35rem;">Remove</button>
            </div>
          </div>
        `).join('')}
      </div>
      <div class="cart-summary">
        <div class="summary-line"><span>Subtotal</span><span>${currency(subtotal)}</span></div>
        <div class="summary-line"><span>Shipping</span><span>${shipping === 0 ? 'Free' : currency(shipping)}</span></div>
        <div class="summary-line summary-total"><span>Total</span><span>${currency(total)}</span></div>
        <button type="button" class="btn btn-primary" style="width:100%;margin-top:0.9rem;" id="proceedCheckoutBtn">Proceed to Checkout &amp; Payment</button>
      </div>
    `;

    $$('[data-cart-dec]', body).forEach(b => b.onclick = () => {
      const entry = state.cart.find(c => Number(c.product_id) === Number(b.dataset.cartDec));
      if (!entry) return;
      if (entry.quantity <= 1) state.cart = state.cart.filter(c => c !== entry);
      else entry.quantity -= 1;
      saveCart();
      renderCartDrawer();
    });
    $$('[data-cart-inc]', body).forEach(b => b.onclick = () => {
      addToCart(b.dataset.cartInc, 1);
      renderCartDrawer();
    });
    $$('[data-cart-rem]', body).forEach(b => b.onclick = () => {
      state.cart = state.cart.filter(c => Number(c.product_id) !== Number(b.dataset.cartRem));
      saveCart();
      renderCartDrawer();
    });
    $('#proceedCheckoutBtn').onclick = () => openCartDrawer('checkout');
  }

  // --- ADMIN PORTAL ---
  async function openAdminPortal() {
    $('#adminModalBackdrop').classList.remove('hidden');
    if (state.staticMode) {
      renderAdminPortal();
      return;
    }
    try {
      const me = await api('/api/admin/me');
      state.admin = me.admin;
      await loadAdminData();
    } catch {
      state.admin = null;
    }
    renderAdminPortal();
  }

  async function loadAdminData() {
    const [pRes, oRes, sRes] = await Promise.all([
      api('/api/admin/products'),
      api('/api/admin/orders'),
      api('/api/admin/settings')
    ]);
    state.adminProducts = pRes.products;
    state.adminOrders = oRes.orders;
    state.adminSettings = sRes.settings;
  }

  function renderAdminPortal() {
    const box = $('#adminPortalContainer');
    if (state.staticMode) {
      box.innerHTML = `
        <div style="max-width:480px;margin:1.5rem auto;text-align:center;">
          <p class="eyebrow">Static Preview Mode</p>
          <h2 style="margin-bottom:0.6rem;">Admin Portal Requires Backend</h2>
          <p style="font-size:0.9rem;color:var(--ink-muted);margin-bottom:1rem;">
            You are viewing a static preview of Urbane Seeds. To edit products, upload seed images, manage orders, or update payment settings, run <code>ruby server.rb</code> locally.
          </p>
        </div>
      `;
      return;
    }
    if (!state.admin) {
      box.innerHTML = `
        <div style="max-width:420px;margin:1.5rem auto;">
          <p class="eyebrow">Urbane Krishi Admin Access</p>
          <h2 style="margin-bottom:0.5rem;">Admin Portal Login</h2>
          <p style="font-size:0.88rem;color:var(--ink-muted);margin-bottom:1.25rem;">Sign in to manage seeds, images, pricing, orders, payment gateways, and Shopify integration.</p>
          <form id="adminLoginForm">
            <div class="form-field">
              <label for="admEmail">Admin Email</label>
              <input id="admEmail" name="email" type="email" required value="admin@urbaneseeds.in">
            </div>
            <div class="form-field">
              <label for="admPass">Password</label>
              <input id="admPass" name="password" type="password" required placeholder="Enter admin password">
            </div>
            <p style="font-size:0.76rem;color:var(--ink-muted);background:var(--bg-sand);padding:0.55rem 0.75rem;border-radius:6px;margin-bottom:1rem;">
              Default setup credentials: <code>admin@urbaneseeds.in</code> / <code>UrbaneSeeds@2026</code> (changeable after login)
            </p>
            <button type="submit" class="btn btn-primary" style="width:100%;">Sign In to Admin Portal</button>
          </form>
        </div>
      `;
      $('#adminLoginForm').onsubmit = async (e) => {
        e.preventDefault();
        try {
          const res = await api('/api/admin/login', {
            method: 'POST',
            body: JSON.stringify({
              email: $('#admEmail').value,
              password: $('#admPass').value
            })
          });
          state.admin = res.admin;
          await loadAdminData();
          renderAdminPortal();
          showToast('Signed in to Urbane Seeds Admin.');
        } catch (err) {
          showToast(err.message);
        }
      };
      return;
    }

    box.innerHTML = `
      <div class="admin-header">
        <div>
          <p class="eyebrow">Urbane Seeds Management</p>
          <h2>Admin Portal <span style="font-size:0.95rem;font-family:var(--sans);font-weight:400;color:var(--ink-muted);">· ${esc(state.admin.email)}</span></h2>
        </div>
        <div style="display:flex;gap:0.6rem;flex-wrap:wrap;padding-right:2.4rem;">
          <a href="/api/admin/shopify-csv" class="btn btn-outline btn-sm">Export Shopify CSV</a>
          <button type="button" class="btn btn-danger btn-sm" id="adminLogoutBtn">Sign Out</button>
        </div>
      </div>

      <div class="admin-tabs">
        <button type="button" class="tab-btn ${state.adminTab === 'products' ? 'active' : ''}" data-adm-tab="products">Seeds &amp; Kits (${state.adminProducts.length})</button>
        <button type="button" class="tab-btn ${state.adminTab === 'orders' ? 'active' : ''}" data-adm-tab="orders">Orders (${state.adminOrders.length})</button>
        <button type="button" class="tab-btn ${state.adminTab === 'settings' ? 'active' : ''}" data-adm-tab="settings">Payments &amp; Shopify Setup</button>
      </div>

      <div id="adminTabContent"></div>
    `;

    $('#adminLogoutBtn').onclick = async () => {
      await api('/api/admin/logout', { method: 'POST' });
      state.admin = null;
      renderAdminPortal();
      showToast('Signed out.');
    };

    $$('[data-adm-tab]', box).forEach(btn => {
      btn.onclick = () => {
        state.adminTab = btn.dataset.admTab;
        state.editingProduct = null;
        renderAdminPortal();
      };
    });

    const content = $('#adminTabContent');

    if (state.adminTab === 'products') {
      if (state.editingProduct) {
        const p = state.editingProduct;
        const isNew = !p.id;
        content.innerHTML = `
          <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:1rem;">
            <h3>${isNew ? 'Add New Seed Packet / Kit' : `Edit: ${esc(p.name)}`}</h3>
            <button type="button" class="btn btn-outline btn-sm" id="cancelEditProdBtn">Back to List</button>
          </div>
          <form id="productEditorForm" class="form-grid" style="background:var(--bg-white);padding:1.25rem;border:1px solid var(--border);border-radius:var(--radius-sm);">
            <div class="form-field">
              <label>Seed / Kit Name</label>
              <input name="name" required value="${esc(p.name || '')}">
            </div>
            <div class="form-field">
              <label>Local / Subtitle</label>
              <input name="local_name" value="${esc(p.local_name || '')}" placeholder="e.g. Bhindi · Summer Edition">
            </div>
            <div class="form-field">
              <label>Season</label>
              <select name="season">
                ${['Summer', 'Rainy', 'Winter'].map(sn => `<option value="${sn}" ${p.season === sn ? 'selected' : ''}>${sn}</option>`).join('')}
              </select>
            </div>
            <div class="form-field">
              <label>Product Type</label>
              <select name="is_kit">
                <option value="0" ${Number(p.is_kit) === 0 ? 'selected' : ''}>Individual Seed Packet</option>
                <option value="1" ${Number(p.is_kit) === 1 ? 'selected' : ''}>Seasonal Seed Kit</option>
              </select>
            </div>
            <div class="form-field">
              <label>Packet Weight Label</label>
              <input name="weight_label" required value="${esc(p.weight_label || '50 g')}">
            </div>
            <div class="form-field">
              <label>Weight (grams)</label>
              <input name="weight_grams" type="number" required value="${esc(p.weight_grams || 50)}">
            </div>
            <div class="form-field">
              <label>Price (INR ₹)</label>
              <input name="price_inr" type="number" required value="${esc(p.price_inr || 69)}">
            </div>
            <div class="form-field">
              <label>Stock Quantity</label>
              <input name="stock" type="number" required value="${esc(p.stock ?? 100)}">
            </div>
            <div class="form-field">
              <label>Sowing Period</label>
              <input name="sowing_period" value="${esc(p.sowing_period || 'February–March')}">
            </div>
            <div class="form-field">
              <label>Sowing Depth</label>
              <input name="sowing_depth" value="${esc(p.sowing_depth || '2–3 cm')}">
            </div>
            <div class="form-field">
              <label>Germination Time</label>
              <input name="germination_days" value="${esc(p.germination_days || '5–10 days')}">
            </div>
            <div class="form-field">
              <label>Harvest Timeline</label>
              <input name="harvest_days" value="${esc(p.harvest_days || '45–60 days')}">
            </div>
            <div class="form-field full">
              <label>Sowing Method</label>
              <input name="sowing_method" value="${esc(p.sowing_method || 'Direct Sowing')}">
            </div>
            <div class="form-field full">
              <label>Image URL or Upload Image</label>
              <div style="display:flex;gap:0.75rem;align-items:center;flex-wrap:wrap;">
                <input name="image_url" id="editImageUrl" style="flex:1;min-width:220px;" value="${esc(p.image_url || '/images/seeds/okra.jpg')}">
                <input type="file" id="uploadSeedImageInput" accept="image/*">
              </div>
            </div>
            <div class="form-field full">
              <label>Short Summary</label>
              <input name="short_summary" required value="${esc(p.short_summary || '')}">
            </div>
            <div class="form-field full">
              <label>Detailed Description</label>
              <textarea name="description" rows="3" required>${esc(p.description || '')}</textarea>
            </div>
            <div class="form-field full">
              <label>Step-by-Step Growing Guide</label>
              <textarea name="growing_guide" rows="3">${esc(p.growing_guide || '')}</textarea>
            </div>
            <div class="form-field">
              <label>Shopify Variant GID (Optional)</label>
              <input name="shopify_variant_gid" value="${esc(p.shopify_variant_gid || '')}" placeholder="gid://shopify/ProductVariant/123456789">
            </div>
            <div class="form-field">
              <label>Visibility</label>
              <select name="active">
                <option value="1" ${Number(p.active ?? 1) === 1 ? 'selected' : ''}>Active (Visible on Store)</option>
                <option value="0" ${Number(p.active) === 0 ? 'selected' : ''}>Hidden / Draft</option>
              </select>
            </div>
            <div class="form-field full" style="display:flex;flex-direction:row;justify-content:flex-end;gap:0.75rem;">
              <button type="submit" class="btn btn-primary">${isNew ? 'Create Seed Product' : 'Save Changes'}</button>
            </div>
          </form>
        `;

        $('#cancelEditProdBtn').onclick = () => {
          state.editingProduct = null;
          renderAdminPortal();
        };

        $('#uploadSeedImageInput').onchange = async (ev) => {
          const file = ev.target.files[0];
          if (!file) return;
          const reader = new FileReader();
          reader.onload = async () => {
            try {
              const up = await api('/api/admin/upload', {
                method: 'POST',
                body: JSON.stringify({ filename: file.name, dataUrl: reader.result })
              });
              $('#editImageUrl').value = up.url;
              showToast('Image uploaded!');
            } catch (err) {
              showToast(err.message);
            }
          };
          reader.readAsDataURL(file);
        };

        $('#productEditorForm').onsubmit = async (e) => {
          e.preventDefault();
          const payload = Object.fromEntries(new FormData(e.target).entries());
          payload.active = payload.active === '1';
          try {
            if (isNew) {
              await api('/api/admin/products', { method: 'POST', body: JSON.stringify(payload) });
              showToast('New seed product added!');
            } else {
              await api(`/api/admin/products/${p.id}`, { method: 'PUT', body: JSON.stringify(payload) });
              showToast('Product updated!');
            }
            state.editingProduct = null;
            await loadAdminData();
            const boot = await api('/api/bootstrap');
            state.products = boot.products;
            renderKits();
            renderKitExplorer();
            renderCatalog();
            renderAdminPortal();
          } catch (err) {
            showToast(err.message);
          }
        };
        return;
      }

      content.innerHTML = `
        <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:1rem;gap:1rem;flex-wrap:wrap;">
          <p style="margin:0;font-size:0.86rem;color:var(--ink-muted);">Manage seed imagery, packet weights, INR prices, stock, and sowing descriptions.</p>
          <button type="button" class="btn btn-primary btn-sm" id="addNewProdBtn">+ Add Seed / Kit</button>
        </div>
        <div class="admin-table-wrap">
          <table class="admin-table">
            <thead>
              <tr>
                <th>Image</th>
                <th>Product</th>
                <th>Season</th>
                <th>Weight</th>
                <th>Price</th>
                <th>Stock</th>
                <th>Actions</th>
              </tr>
            </thead>
            <tbody>
              ${state.adminProducts.map(p => `
                <tr>
                  <td><img class="admin-thumb" src="${esc(assetUrl(p.image_url))}" alt=""></td>
                  <td>
                    <strong style="color:var(--green-deep);">${esc(p.name)}</strong>
                    <div style="font-size:0.75rem;color:var(--ink-muted);">${esc(p.sowing_period)}</div>
                  </td>
                  <td><span class="status-badge">${esc(p.season)}</span></td>
                  <td>${esc(p.weight_label)}</td>
                  <td>${currency(p.price_inr)}</td>
                  <td>${p.stock}</td>
                  <td>
                    <div style="display:flex;gap:0.4rem;">
                      <button type="button" class="btn btn-outline btn-sm" data-adm-edit="${p.id}">Edit</button>
                      <button type="button" class="btn btn-danger btn-sm" data-adm-del="${p.id}">Delete</button>
                    </div>
                  </td>
                </tr>
              `).join('')}
            </tbody>
          </table>
        </div>
      `;

      $('#addNewProdBtn').onclick = () => {
        state.editingProduct = { season: 'Summer', is_kit: 0, stock: 100, active: 1 };
        renderAdminPortal();
      };
      $$('[data-adm-edit]', content).forEach(b => b.onclick = () => {
        state.editingProduct = state.adminProducts.find(x => Number(x.id) === Number(b.dataset.admEdit));
        renderAdminPortal();
      });
      $$('[data-adm-del]', content).forEach(b => b.onclick = async () => {
        if (!confirm('Delete this seed product?')) return;
        await api(`/api/admin/products/${b.dataset.admDel}`, { method: 'DELETE' });
        await loadAdminData();
        const boot = await api('/api/bootstrap');
        state.products = boot.products;
        renderKits();
        renderKitExplorer();
        renderCatalog();
        renderAdminPortal();
        showToast('Product deleted.');
      });
    } else if (state.adminTab === 'orders') {
      content.innerHTML = state.adminOrders.length === 0
        ? `<p style="color:var(--ink-muted);padding:2rem;text-align:center;background:var(--bg-white);border:1px solid var(--border);border-radius:var(--radius-sm);">No orders yet. Place a test order through the shopping bag to inspect fulfillment &amp; payment tracking.</p>`
        : `
          <div class="admin-table-wrap">
            <table class="admin-table">
              <thead>
                <tr>
                  <th>Order #</th>
                  <th>Customer</th>
                  <th>Items</th>
                  <th>Total</th>
                  <th>Payment</th>
                  <th>Fulfillment</th>
                </tr>
              </thead>
              <tbody>
                ${state.adminOrders.map(o => `
                  <tr>
                    <td><strong>${esc(o.order_number)}</strong><div style="font-size:0.74rem;color:var(--ink-muted);">${esc(o.created_at)}</div></td>
                    <td>${esc(o.customer_name)}<div style="font-size:0.75rem;color:var(--ink-muted);">${esc(o.city)}, ${esc(o.pincode)}</div></td>
                    <td>${(o.items || []).map(i => `${esc(i.product_name)} ×${i.quantity}`).join('<br>')}</td>
                    <td><strong>${currency(o.total_inr)}</strong><div style="font-size:0.74rem;color:var(--ink-muted);">${esc(o.payment_method)}</div></td>
                    <td>
                      <select data-order-pay="${o.id}">
                        ${['Paid', 'COD Pending', 'Redirected to Shopify', 'Refunded'].map(st => `<option ${o.payment_status === st ? 'selected' : ''}>${st}</option>`).join('')}
                      </select>
                    </td>
                    <td>
                      <select data-order-ful="${o.id}">
                        ${['Processing', 'Packed', 'Shipped', 'Delivered'].map(st => `<option ${o.fulfillment_status === st ? 'selected' : ''}>${st}</option>`).join('')}
                      </select>
                    </td>
                  </tr>
                `).join('')}
              </tbody>
            </table>
          </div>
        `;

      $$('[data-order-pay], [data-order-ful]', content).forEach(sel => {
        sel.onchange = async () => {
          const id = sel.dataset.orderPay || sel.dataset.orderFul;
          const paySel = $(`[data-order-pay="${id}"]`, content);
          const fulSel = $(`[data-order-ful="${id}"]`, content);
          await api(`/api/admin/orders/${id}`, {
            method: 'PUT',
            body: JSON.stringify({ payment_status: paySel.value, fulfillment_status: fulSel.value })
          });
          showToast('Order status updated.');
        };
      });
    } else if (state.adminTab === 'settings') {
      const s = state.adminSettings;
      content.innerHTML = `
        <form id="adminSettingsForm" class="form-grid" style="background:var(--bg-white);padding:1.25rem;border:1px solid var(--border);border-radius:var(--radius-sm);margin-bottom:1.25rem;">
          <div class="form-field full"><h3 style="font-size:1.25rem;">Payment Gateways &amp; Shipping</h3></div>
          <div class="form-field">
            <label>Free Shipping Threshold (₹)</label>
            <input name="free_shipping_threshold" type="number" value="${esc(s.free_shipping_threshold || 499)}">
          </div>
          <div class="form-field">
            <label>Standard Shipping Fee (₹)</label>
            <input name="shipping_fee" type="number" value="${esc(s.shipping_fee || 49)}">
          </div>
          <div class="form-field">
            <label>Razorpay Key ID</label>
            <input name="razorpay_key_id" value="${esc(s.razorpay_key_id || '')}">
          </div>
          <div class="form-field">
            <label>Razorpay Mode</label>
            <select name="razorpay_mode">
              <option value="test" ${s.razorpay_mode === 'test' ? 'selected' : ''}>Test / Sandbox</option>
              <option value="live" ${s.razorpay_mode === 'live' ? 'selected' : ''}>Live</option>
            </select>
          </div>
          <div class="form-field">
            <label>Merchant UPI ID</label>
            <input name="upi_id" value="${esc(s.upi_id || '')}">
          </div>
          <div class="form-field">
            <label>Cash on Delivery (COD)</label>
            <select name="cod_enabled">
              <option value="true" ${s.cod_enabled === 'true' ? 'selected' : ''}>Enabled</option>
              <option value="false" ${s.cod_enabled === 'false' ? 'selected' : ''}>Disabled</option>
            </select>
          </div>
          <div class="form-field">
            <label>Expert Support Email</label>
            <input name="support_email" value="${esc(s.support_email || '')}">
          </div>
          <div class="form-field">
            <label>Expert Support Phone</label>
            <input name="support_phone" value="${esc(s.support_phone || '')}">
          </div>

          <div class="form-field full" style="margin-top:0.5rem;"><h3 style="font-size:1.25rem;">Shopify Storefront Integration</h3></div>
          <div class="form-field">
            <label>Shopify Store Domain</label>
            <input name="shopify_store_domain" value="${esc(s.shopify_store_domain || '')}" placeholder="urbane-seeds.myshopify.com">
          </div>
          <div class="form-field">
            <label>Shopify Storefront Access Token</label>
            <input name="shopify_storefront_token" value="${esc(s.shopify_storefront_token || '')}" placeholder="Storefront API public token">
          </div>
          <div class="form-field">
            <label>Enable Shopify Hosted Checkout</label>
            <select name="shopify_checkout_enabled">
              <option value="false" ${s.shopify_checkout_enabled !== 'true' ? 'selected' : ''}>Disabled (Local UPI/Razorpay/COD)</option>
              <option value="true" ${s.shopify_checkout_enabled === 'true' ? 'selected' : ''}>Enabled (Redirect to Shopify Cart)</option>
            </select>
          </div>
          <div class="form-field" style="justify-content:flex-end;">
            <button type="submit" class="btn btn-primary">Save Payment &amp; Shopify Settings</button>
          </div>
        </form>

        <form id="adminPasswordForm" class="form-grid" style="background:var(--bg-white);padding:1.25rem;border:1px solid var(--border);border-radius:var(--radius-sm);">
          <div class="form-field">
            <label>Change Admin Password (min 8 characters)</label>
            <input type="password" name="new_password" minlength="8" required placeholder="New strong password">
          </div>
          <div class="form-field" style="justify-content:flex-end;">
            <button type="submit" class="btn btn-outline">Update Password</button>
          </div>
        </form>
      `;

      $('#adminSettingsForm').onsubmit = async (e) => {
        e.preventDefault();
        const payload = Object.fromEntries(new FormData(e.target).entries());
        await api('/api/admin/settings', { method: 'PUT', body: JSON.stringify(payload) });
        const boot = await api('/api/bootstrap');
        state.settings = boot.settings;
        applySettingsToDom();
        await loadAdminData();
        showToast('Payment & Shopify settings saved.');
      };

      $('#adminPasswordForm').onsubmit = async (e) => {
        e.preventDefault();
        try {
          const payload = Object.fromEntries(new FormData(e.target).entries());
          await api('/api/admin/password', { method: 'POST', body: JSON.stringify(payload) });
          e.target.reset();
          showToast('Admin password updated.');
        } catch (err) {
          showToast(err.message);
        }
      };
    }
  }

  // --- EVENT DELEGATION & INIT ---
  function bindEvents() {
    document.addEventListener('click', (e) => {
      const inspectKit = e.target.closest('[data-inspect-kit]');
      if (inspectKit) {
        state.activeExplorerKitSeason = inspectKit.dataset.inspectKit;
        renderKitExplorer();
        $('#kitExplorer').scrollIntoView({ behavior: 'smooth', block: 'start' });
        return;
      }
      const openProd = e.target.closest('[data-open-product]');
      if (openProd) {
        openProductModal(openProd.dataset.openProduct);
        return;
      }
      const addCart = e.target.closest('[data-add-cart]');
      if (addCart) {
        addToCart(addCart.dataset.addCart, 1);
        return;
      }
      const jump = e.target.closest('[data-jump-season]');
      if (jump) {
        state.activeSeason = jump.dataset.jumpSeason;
        $$('#seasonTabs .tab-btn').forEach(b => b.classList.toggle('active', b.dataset.season === state.activeSeason));
        renderCatalog();
      }
    });

    $$('#seasonTabs .tab-btn').forEach(btn => {
      btn.onclick = () => {
        state.activeSeason = btn.dataset.season;
        $$('#seasonTabs .tab-btn').forEach(b => b.classList.toggle('active', b === btn));
        renderCatalog();
      };
    });

    const syncSearch = (val) => {
      state.searchQuery = val;
      $('#catalogSearch').value = val;
      $('#quickSearchInput').value = val;
      renderCatalog();
    };

    $('#catalogSearch').oninput = (e) => syncSearch(e.target.value);
    $('#quickSearchInput').oninput = (e) => {
      syncSearch(e.target.value);
      if (e.target.value.trim().length > 0) {
        $('#catalog').scrollIntoView({ behavior: 'smooth', block: 'start' });
      }
    };

    $('#headerSearchToggle').onclick = () => {
      $('#headerSearchBar').classList.toggle('hidden');
      if (!$('#headerSearchBar').classList.contains('hidden')) $('#quickSearchInput').focus();
    };
    $('#closeSearchBtn').onclick = () => $('#headerSearchBar').classList.add('hidden');

    $$('#faqCategoryTabs .tab-btn').forEach(btn => {
      btn.onclick = () => {
        state.activeFaqCategory = btn.dataset.cat;
        $$('#faqCategoryTabs .tab-btn').forEach(b => b.classList.toggle('active', b === btn));
        renderFaqs();
      };
    });

    $('#toggleAllFaqsBtn').onclick = () => {
      state.allFaqsExpanded = !state.allFaqsExpanded;
      renderFaqs();
    };

    $('#closeProductModal').onclick = () => $('#productModalBackdrop').classList.add('hidden');
    $('#productModalBackdrop').onclick = (e) => {
      if (e.target === $('#productModalBackdrop')) $('#productModalBackdrop').classList.add('hidden');
    };

    $('#openCartBtn').onclick = () => openCartDrawer('cart');
    $('#closeCartBtn').onclick = () => $('#cartBackdrop').classList.add('hidden');
    $('#cartBackdrop').onclick = (e) => {
      if (e.target === $('#cartBackdrop')) $('#cartBackdrop').classList.add('hidden');
    };

    $('#openAdminBtn').onclick = openAdminPortal;
    $('#footerAdminBtn').onclick = openAdminPortal;
    $('#closeAdminModal').onclick = () => $('#adminModalBackdrop').classList.add('hidden');
    $('#adminModalBackdrop').onclick = (e) => {
      if (e.target === $('#adminModalBackdrop')) $('#adminModalBackdrop').classList.add('hidden');
    };
  }

  async function loadBootstrapData() {
    const isStaticHost = window.location.hostname.endsWith('github.io') || window.location.protocol === 'file:';
    if (!isStaticHost) {
      try {
        const data = await api('/api/bootstrap');
        state.staticMode = false;
        return data;
      } catch {
        // Fall back to bundled static snapshot when backend is not running.
      }
    }
    const res = await fetch('data/bootstrap.json', { cache: 'no-store' });
    if (!res.ok) throw new Error(`Request failed (${res.status})`);
    state.staticMode = true;
    return res.json();
  }

  async function init() {
    bindEvents();
    updateCartBadge();
    try {
      const data = await loadBootstrapData();
      state.settings = data.settings || {};
      state.products = data.products || [];
      state.faqs = data.faqs || [];
      state.admin = data.admin || null;

      applySettingsToDom();
      renderKits();
      renderKitExplorer();
      renderCatalog();
      renderFaqs();

      if (window.location.pathname === '/admin' || window.location.hash === '#admin') {
        openAdminPortal();
      }
    } catch (err) {
      showToast(`Failed to load storefront: ${err.message}`);
    }
  }

  init();
})();
