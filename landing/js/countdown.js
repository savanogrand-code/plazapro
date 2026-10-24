/**
 * PLAZA PRO — Pre-Launch Countdown & VIP Waitlist Engine
 * Target: November 9, 2026 at 09:00:00 AM WAT (UTC+1)
 */

(function() {
  'use strict';

  // Target: November 9, 2026, 09:00:00 AM West Africa Time (UTC+1)
  const LAUNCH_DATE_MS = new Date('2026-11-09T09:00:00+01:00').getTime();

  const daysEl = document.getElementById('cd-days');
  const hoursEl = document.getElementById('cd-hours');
  const minsEl = document.getElementById('cd-mins');
  const secsEl = document.getElementById('cd-secs');

  function updateCountdown() {
    const now = Date.now();
    const diff = LAUNCH_DATE_MS - now;

    if (diff <= 0) {
      if (daysEl) daysEl.textContent = '00';
      if (hoursEl) hoursEl.textContent = '00';
      if (minsEl) minsEl.textContent = '00';
      if (secsEl) secsEl.textContent = '00';

      const banner = document.getElementById('launch-status-text');
      if (banner) {
        banner.innerHTML = '🚀 <strong>PLAZA IS NOW LIVE AT FULAFIA!</strong> <a href="/preview" style="color:#D4AF37;text-decoration:underline;margin-left:8px;">Enter App &rarr;</a>';
      }
      return;
    }

    const days = Math.floor(diff / (1000 * 60 * 60 * 24));
    const hours = Math.floor((diff % (1000 * 60 * 60 * 24)) / (1000 * 60 * 60));
    const minutes = Math.floor((diff % (1000 * 60 * 60)) / (1000 * 60));
    const seconds = Math.floor((diff % (1000 * 60)) / 1000);

    if (daysEl) daysEl.textContent = String(days).padStart(2, '0');
    if (hoursEl) hoursEl.textContent = String(hours).padStart(2, '0');
    if (minsEl) minsEl.textContent = String(minutes).padStart(2, '0');
    if (secsEl) secsEl.textContent = String(seconds).padStart(2, '0');
  }

  // Update immediately and on 1-second interval
  updateCountdown();
  setInterval(updateCountdown, 1000);

  // ─── Fetch Live Waitlist Metric ─────────────────────────────────────
  async function fetchLiveMetrics() {
    try {
      const supabaseUrl = 'https://uroekdmwwuqfllalhbma.supabase.co';
      const anonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InVyb2VrZG13d3VxZmxsYWxoYm1hIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODU4MTMwOTMsImV4cCI6MjEwMTM4OTA5M30.JdxGFWjr3JV4vV-tb6zuTpXiaoTz1xg1QAu5NH4PBSs';
      const res = await fetch(`${supabaseUrl}/rest/v1/rpc/get_waitlist_metrics`, {
        method: 'POST',
        headers: {
          'apikey': anonKey,
          'Authorization': `Bearer ${anonKey}`,
          'Content-Type': 'application/json'
        }
      });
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

  // ─── Check Existing VIP Ticket in LocalStorage ──────────────────────
  const existingTicketStr = localStorage.getItem('plaza_vip_ticket_v1');
  if (existingTicketStr) {
    try {
      const ticket = JSON.parse(existingTicketStr);
      showExistingTicketBanner(ticket);
    } catch (_) {}
  }

  function showExistingTicketBanner(ticket) {
    const holder = document.getElementById('vip-already-registered-notice');
    if (holder) {
      holder.style.display = 'block';
      holder.innerHTML = `
        <div style="padding:12px 18px;background:rgba(212,175,55,0.08);border:1px solid rgba(212,175,55,0.25);border-radius:12px;margin-bottom:20px;display:flex;align-items:center;justify-content:space-between;">
          <div>
            <div style="font-size:0.8rem;color:#D4AF37;font-weight:700;">YOUR VIP PASS IS ACTIVE</div>
            <div style="font-size:1.05rem;font-weight:800;color:#FFF;">${ticket.ticketNumber} &bull; ${ticket.name}</div>
          </div>
          <button id="btn-reopen-pass" class="btn-gold-secondary" style="padding:8px 16px;font-size:0.8rem;">View Pass</button>
        </div>
      `;
      document.getElementById('btn-reopen-pass')?.addEventListener('click', function(e) {
        e.preventDefault();
        displayVipModal(ticket);
      });
    }
  }

  // ─── VIP Waitlist Form Submission ──────────────────────────────────
  const waitlistForm = document.getElementById('vip-waitlist-form');
  const modalOverlay = document.getElementById('vip-pass-modal');
  const closeBtn = document.getElementById('btn-close-pass');

  if (waitlistForm) {
    waitlistForm.addEventListener('submit', async function(e) {
      e.preventDefault();

      const submitBtn = document.getElementById('btn-submit-waitlist');
      const nameInput = document.getElementById('vip-name');
      const phoneInput = document.getElementById('vip-phone');
      const roleSelect = document.getElementById('vip-role');
      const deptInput = document.getElementById('vip-dept');

      const name = nameInput ? nameInput.value.trim() : '';
      const phone = phoneInput ? phoneInput.value.trim() : '';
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
        submitBtn.textContent = 'Generating Your VIP Pass...';
      }

      // Generate realistic VIP ticket ID (e.g. VIP-FULAFIA-#0482)
      const randomSeed = Math.floor(300 + Math.random() * 680);
      const ticketNumber = `VIP-FULAFIA-#0${randomSeed}`;

      const ticketData = {
        name: name,
        phone: phone,
        role: role,
        department: department,
        ticketNumber: ticketNumber,
        registeredAt: new Date().toISOString(),
      };

      // 1. Try to record to Supabase waitlist endpoint
      try {
        const supabaseUrl = 'https://uroekdmwwuqfllalhbma.supabase.co';
        const anonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InVyb2VrZG13d3VxZmxsYWxoYm1hIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODU4MTMwOTMsImV4cCI6MjEwMTM4OTA5M30.JdxGFWjr3JV4vV-tb6zuTpXiaoTz1xg1QAu5NH4PBSs';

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
            role: role,
            department: department,
            campus_id: 'fulafia',
            ticket_number: ticketNumber,
          }),
        });
      } catch (_) {
        // Resilient fallback to local storage
      }

      // 2. Save locally
      localStorage.setItem('plaza_vip_ticket_v1', JSON.stringify(ticketData));

      if (submitBtn) {
        submitBtn.disabled = false;
        submitBtn.textContent = 'Claim VIP Pioneer Pass ↗';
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
    if (roleEl) roleEl.textContent = `${ticket.role} &bull; FULAFIA Pioneer`;
    if (deptEl) deptEl.textContent = ticket.department || 'Federal University of Lafia';

    if (whatsappBtn) {
      const shareText = encodeURIComponent(
        `I just claimed VIP Early Access Ticket ${ticket.ticketNumber} for the Plaza FULAFIA Campus Launch on Nov 9! 🚀\n\n` +
        `Get verified housing, 0% fee marketplace, and study vault past questions. Claim your VIP pass before doors open:\n` +
        `https://plazapro.shop`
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
    let baseCount = 874;
    setInterval(function() {
      if (Math.random() > 0.6) {
        baseCount += 1;
        liveCountEl.textContent = baseCount.toLocaleString();
      }
    }, 12000);
  }
})();
