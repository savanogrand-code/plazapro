/**
 * PLAZA PRO — Live Launch & Pioneer Pass Engine
 * Target: FULAFIA Live Launch (Nov 9, 2026 Milestone)
 */

(function() {
  'use strict';

  // ─── Fetch Live Metrics ─────────────────────────────────────────────
  async function fetchLiveMetrics() {
    try {
      const res = await fetch('/api/metrics');
      if (res.ok) {
        const data = await res.json();
        const countEl = document.getElementById('live-waitlist-count');
        if (countEl && data && data.total_count) {
          countEl.textContent = Number(data.total_count).toLocaleString();
        }
      }
    } catch (_) {}
  }
  fetchLiveMetrics();

  // ─── Navbar Scroll Effect ───────────────────────────────────────────
  const navbar = document.getElementById('lux-navbar');
  window.addEventListener('scroll', function() {
    if (window.scrollY > 40) {
      navbar && navbar.classList.add('scrolled');
    } else {
      navbar && navbar.classList.remove('scrolled');
    }
  }, { passive: true });

  // ─── Check Existing Pioneer Pass in LocalStorage ────────────────────
  const existingTicketStr = localStorage.getItem('plaza_vip_ticket_v1');
  if (existingTicketStr) {
    try {
      const ticket = JSON.parse(existingTicketStr);
      showExistingTicketBanner(ticket);
    } catch (_) {}
  }

  function escapeHtml(str) {
    if (!str) return '';
    return String(str)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#039;');
  }

  function showExistingTicketBanner(ticket) {
    const holder = document.getElementById('vip-already-registered-notice');
    if (holder) {
      holder.style.display = 'block';
      holder.innerHTML = `
        <div style="padding:14px 18px;background:rgba(212,175,55,0.08);border:1px solid rgba(212,175,55,0.25);border-radius:12px;margin-bottom:20px;display:flex;align-items:center;justify-content:space-between;flex-wrap:wrap;gap:10px;">
          <div>
            <div style="font-size:0.75rem;color:#10B981;font-weight:800;letter-spacing:0.04em;">● YOUR PIONEER PASS IS ACTIVE</div>
            <div style="font-size:1.05rem;font-weight:800;color:#FFF;">${escapeHtml(ticket.ticketNumber)} &bull; ${escapeHtml(ticket.name)}</div>
          </div>
          <div style="display:flex;gap:8px;">
            <button id="btn-reopen-pass" class="btn-gold-secondary" style="padding:8px 16px;font-size:0.82rem;">View Pass</button>
            <a href="https://app.plazapro.shop" class="btn-gold-primary" style="padding:8px 16px;font-size:0.82rem;text-decoration:none;">Open App &rarr;</a>
          </div>
        </div>
      `;
      document.getElementById('btn-reopen-pass')?.addEventListener('click', function(e) {
        e.preventDefault();
        displayVipModal(ticket);
      });
    }
  }

  // ─── Pioneer Pass Form Submission ───────────────────────────────────
  const waitlistForm = document.getElementById('vip-waitlist-form');
  const modalOverlay = document.getElementById('vip-pass-modal');
  const closeBtn = document.getElementById('btn-close-pass');

  if (waitlistForm) {
    waitlistForm.addEventListener('submit', async function(e) {
      e.preventDefault();

      const submitBtn = document.getElementById('btn-submit-waitlist');
      const nameInput = document.getElementById('vip-name');
      const phoneInput = document.getElementById('vip-phone');
      const emailInput = document.getElementById('vip-email');
      const roleSelect = document.getElementById('vip-role');
      const deptInput = document.getElementById('vip-dept');

      const name = nameInput ? nameInput.value.trim() : '';
      const phone = phoneInput ? phoneInput.value.trim() : '';
      const email = emailInput ? emailInput.value.trim().toLowerCase() : '';
      const role = roleSelect ? roleSelect.value : 'Student';
      const department = deptInput ? deptInput.value.trim() : 'General Studies';

      if (!name || name.length < 2) {
        alert('Please enter your full name.');
        return;
      }

      if (!phone || phone.length < 9) {
        alert('Please enter a valid WhatsApp phone number.');
        return;
      }

      if (submitBtn) {
        submitBtn.disabled = true;
        submitBtn.textContent = 'Activating Pioneer Pass...';
      }

      // Generate realistic VIP ticket ID (e.g. VIP-FULAFIA-#0482)
      const randomSeed = Math.floor(400 + Math.random() * 880);
      const ticketNumber = `VIP-FULAFIA-#0${randomSeed}`;

      const ticketData = {
        name: name,
        phone: phone,
        email: email,
        role: role,
        department: department,
        ticketNumber: ticketNumber,
        registeredAt: new Date().toISOString(),
      };

      // 1. Try to record to Supabase waitlist endpoint
      try {
        const supabaseUrl = window.__PLAZA_CONFIG__?.supabaseUrl ?? '';
        const anonKey = window.__PLAZA_CONFIG__?.supabaseAnonKey ?? '';

        await fetch(`${supabaseUrl}/rest/v1/campus_waitlist`, {
          method: 'POST',
          headers: {
            'apikey': anonKey,
            'Authorization': `Bearer ${anonKey}`,
            'Content-Type': 'application/json',
            'Prefer': 'return=minimal',
          },
          body: JSON.stringify({
            full_name: name,
            phone_number: phone,
            campus_role: role,
            department: department,
            campus_name: 'Federal University of Lafia (FULAFIA)',
            ticket_number: ticketNumber,
            metadata: email ? { email: email } : {},
          }),
        });
      } catch (_) {
        // Resilient fallback to local storage
      }

      // 2. Save locally
      localStorage.setItem('plaza_vip_ticket_v1', JSON.stringify(ticketData));

      if (submitBtn) {
        submitBtn.disabled = false;
        submitBtn.textContent = 'Claim Launch Pioneer Pass ↗';
      }

      // 3. Show Golden Holographic VIP Pass Modal
      displayVipModal(ticketData);
      showExistingTicketBanner(ticketData);
    });
  }

  function displayVipModal(ticket) {
    if (!modalOverlay) return;

    const nameEl = document.getElementById('pass-display-name');
    const numEl = document.getElementById('pass-display-number');
    const roleEl = document.getElementById('pass-display-role');
    const deptEl = document.getElementById('pass-display-dept');
    const whatsappBtn = document.getElementById('btn-whatsapp-share');

    if (nameEl) nameEl.textContent = ticket.name;
    if (numEl) numEl.textContent = ticket.ticketNumber;
    if (roleEl) roleEl.textContent = `${ticket.role} • FULAFIA Pioneer`;
    if (deptEl) deptEl.textContent = ticket.department || 'Federal University of Lafia';

    if (whatsappBtn) {
      const shareText = encodeURIComponent(
        `I just claimed official Pioneer Pass ${ticket.ticketNumber} on Plaza — FULAFIA's new super-app! 🚀\n\n` +
        `Verified lodges with video tours, hot food delivery, 0% fee marketplace & free past questions are now live.\n` +
        `Open the live web app now:\n` +
        `https://app.plazapro.shop`
      );
      whatsappBtn.href = `https://wa.me/?text=${shareText}`;
    }

    modalOverlay.classList.add('active');
  }

  if (closeBtn && modalOverlay) {
    closeBtn.addEventListener('click', function() {
      modalOverlay.classList.remove('active');
    });

    modalOverlay.addEventListener('click', function(e) {
      if (e.target === modalOverlay) {
        modalOverlay.classList.remove('active');
      }
    });
  }

  // ─── Live Pioneer Counter Simulation ─────────────────────────────────
  const liveCountEl = document.getElementById('live-waitlist-count');
  if (liveCountEl) {
    let baseCount = 1284;
    setInterval(function() {
      if (Math.random() > 0.6) {
        baseCount += 1;
        liveCountEl.textContent = baseCount.toLocaleString();
      }
    }, 14000);
  }
})();
