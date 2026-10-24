/**
 * PLAZA PRO — Interactive Flagship Smartphone Showcase Script
 * Handles real-time tab switching, auto-cycling, pause-on-hover,
 * and micro-interactions within the phone bezel mockup.
 */

(function () {
  'use strict';

  document.addEventListener('DOMContentLoaded', initShowcase);

  function initShowcase() {
    const tabs = document.querySelectorAll('.phone-tab-btn');
    const panes = document.querySelectorAll('.phone-screen-pane');
    const showcaseContainer = document.querySelector('.phone-showcase-container');

    if (!tabs.length || !panes.length) return;

    let activeIndex = 0;
    let cycleInterval = null;
    const CYCLE_DURATION = 5000; // 5 seconds per vertical

    // Update real-time clock in phone status bar
    function updatePhoneClock() {
      const clockEl = document.getElementById('phone-status-time');
      if (!clockEl) return;
      const now = new Date();
      let hours = now.getHours();
      let minutes = now.getMinutes();
      const ampm = hours >= 12 ? 'PM' : 'AM';
      hours = hours % 12;
      hours = hours ? hours : 12; // 12-hour format
      const formattedMins = minutes < 10 ? '0' + minutes : minutes;
      clockEl.textContent = `${hours}:${formattedMins} ${ampm}`;
    }
    updatePhoneClock();
    setInterval(updatePhoneClock, 30000);

    // Switch to specified tab index
    function activateTab(index, isUserInteraction = false) {
      if (index < 0 || index >= tabs.length) return;
      activeIndex = index;

      tabs.forEach((tab, i) => {
        if (i === index) {
          tab.classList.add('active');
          tab.setAttribute('aria-selected', 'true');
        } else {
          tab.classList.remove('active');
          tab.setAttribute('aria-selected', 'false');
        }
      });

      panes.forEach((pane, i) => {
        if (i === index) {
          pane.classList.add('active');
        } else {
          pane.classList.remove('active');
        }
      });

      if (isUserInteraction) {
        restartCycle();
      }
    }

    // Attach click events to tabs
    tabs.forEach((tab, i) => {
      tab.addEventListener('click', (e) => {
        e.preventDefault();
        activateTab(i, true);
      });
    });

    // Auto-cycle function
    function startCycle() {
      if (cycleInterval) clearInterval(cycleInterval);
      cycleInterval = setInterval(() => {
        const nextIndex = (activeIndex + 1) % tabs.length;
        activateTab(nextIndex, false);
      }, CYCLE_DURATION);
    }

    function pauseCycle() {
      if (cycleInterval) {
        clearInterval(cycleInterval);
        cycleInterval = null;
      }
    }

    function restartCycle() {
      pauseCycle();
      startCycle();
    }

    // Start auto-cycling
    startCycle();

    // Pause on hover or touch inside showcase container
    if (showcaseContainer) {
      showcaseContainer.addEventListener('mouseenter', pauseCycle);
      showcaseContainer.addEventListener('mouseleave', startCycle);
      showcaseContainer.addEventListener('touchstart', pauseCycle, { passive: true });
    }

    // Mockup in-screen micro-actions
    panes.forEach(pane => {
      pane.addEventListener('click', (e) => {
        const target = e.target.closest('[data-mockup-action]');
        if (!target) return;
        e.preventDefault();
        e.stopPropagation();

        const action = target.getAttribute('data-mockup-action');
        showMockupToast(pane, action);
      });
    });

    function showMockupToast(pane, actionName) {
      let existingToast = pane.querySelector('.mockup-toast');
      if (existingToast) existingToast.remove();

      const toast = document.createElement('div');
      toast.className = 'mockup-toast';

      let text = '⚡ Opening in Plaza Super-App...';
      if (actionName === 'like') text = '❤️ Added to your FULAFIA wishlist!';
      if (actionName === 'tour') text = '🎥 Playing 4K Video Walkthrough...';
      if (actionName === 'offer') text = '💬 Opening direct student chat...';
      if (actionName === 'cart') text = '🍲 Added to meal basket!';
      if (actionName === 'pdf') text = '📚 Opening offline study reader...';
      if (actionName === 'match') text = '🤝 Compatibility score: 94% match!';

      toast.innerHTML = `<span>${text}</span>`;
      pane.appendChild(toast);

      setTimeout(() => {
        toast.classList.add('show');
      }, 20);

      setTimeout(() => {
        toast.classList.remove('show');
        setTimeout(() => toast.remove(), 300);
      }, 2200);
    }

    // Navbar scroll listener for sticky frosted glass effect
    const navbar = document.getElementById('lux-navbar');
    if (navbar) {
      window.addEventListener('scroll', () => {
        if (window.scrollY > 40) {
          navbar.classList.add('scrolled');
        } else {
          navbar.classList.remove('scrolled');
        }
      });
    }

    // Campus Vote counter logic
    const voteButtons = document.querySelectorAll('.campus-vote-btn');
    voteButtons.forEach(btn => {
      btn.addEventListener('click', () => {
        const countEl = btn.querySelector('.vote-count');
        if (btn.classList.contains('voted')) return;
        btn.classList.add('voted');
        if (countEl) {
          const currentCount = parseInt(countEl.textContent.replace(/,/g, ''), 10) || 0;
          countEl.textContent = (currentCount + 1).toLocaleString();
        }
        btn.style.borderColor = '#D4AF37';
        btn.style.background = 'rgba(212, 175, 55, 0.15)';
      });
    });
  }
})();
