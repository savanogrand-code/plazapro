/**
 * Plaza Landing Page JavaScript
 * Features: Scroll animations, count-up stats, navbar blur, mobile drawer, FAQ accordion, Testimonial rotater
 */

document.addEventListener('DOMContentLoaded', () => {
  // 1. Navbar Scroll Blur Effect
  const navbar = document.querySelector('.navbar');
  window.addEventListener('scroll', () => {
    if (window.scrollY > 40) {
      navbar.classList.add('scrolled');
    } else {
      navbar.classList.remove('scrolled');
    }
  });

  // 2. Mobile Navigation Drawer
  const hamburger = document.querySelector('.nav-hamburger');
  const mobileDrawer = document.querySelector('.mobile-nav-drawer');
  const mobileBackdrop = document.querySelector('.mobile-nav-backdrop');
  const mobileClose = document.querySelector('.mobile-nav-close');
  const mobileLinks = document.querySelectorAll('.mobile-nav-list a');

  function openMobileMenu() {
    mobileDrawer.classList.add('open');
    mobileBackdrop.classList.add('open');
    document.body.style.overflow = 'hidden';
  }

  function closeMobileMenu() {
    mobileDrawer.classList.remove('open');
    mobileBackdrop.classList.remove('open');
    document.body.style.overflow = '';
  }

  if (hamburger) hamburger.addEventListener('click', openMobileMenu);
  if (mobileClose) mobileClose.addEventListener('click', closeMobileMenu);
  if (mobileBackdrop) mobileBackdrop.addEventListener('click', closeMobileMenu);
  mobileLinks.forEach(link => link.addEventListener('click', closeMobileMenu));

  // 3. Scroll-triggered Reveal Animations (Intersection Observer)
  const animatedElements = document.querySelectorAll('.animate-on-scroll');
  const observerOptions = {
    root: null,
    rootMargin: '0px 0px -80px 0px',
    threshold: 0.1
  };

  const observer = new IntersectionObserver((entries, obs) => {
    entries.forEach(entry => {
      if (entry.isIntersecting) {
        entry.target.classList.add('in-view');
        obs.unobserve(entry.target);
      }
    });
  }, observerOptions);

  animatedElements.forEach(el => observer.observe(el));

  // 4. Count-up Animation for Statistics
  const statNumbers = document.querySelectorAll('.hero-stat-number, .stat-counter');
  let hasAnimatedStats = false;

  const statsObserver = new IntersectionObserver((entries) => {
    entries.forEach(entry => {
      if (entry.isIntersecting && !hasAnimatedStats) {
        hasAnimatedStats = true;
        statNumbers.forEach(stat => {
          const target = parseInt(stat.getAttribute('data-target') || stat.innerText.replace(/[^0-9]/g, ''));
          const suffix = stat.getAttribute('data-suffix') || '+';
          const prefix = stat.getAttribute('data-prefix') || '';
          const duration = 1800; // ms
          const frameDuration = 1000 / 60;
          const totalFrames = Math.round(duration / frameDuration);
          let frame = 0;

          const counter = setInterval(() => {
            frame++;
            const progress = frame / totalFrames;
            const currentCount = Math.round(target * easeOutQuad(progress));

            stat.innerText = `${prefix}${currentCount.toLocaleString()}${suffix}`;

            if (frame === totalFrames) {
              clearInterval(counter);
              stat.innerText = `${prefix}${target.toLocaleString()}${suffix}`;
            }
          }, frameDuration);
        });
      }
    });
  }, { threshold: 0.3 });

  const statsSection = document.querySelector('.hero-stats-row') || document.querySelector('.trust-bar');
  if (statsSection) statsObserver.observe(statsSection);

  function easeOutQuad(t) {
    return t * (2 - t);
  }

  // 5. FAQ Accordion
  const faqItems = document.querySelectorAll('.faq-item');
  faqItems.forEach(item => {
    const header = item.querySelector('.faq-header');
    header.addEventListener('click', () => {
      const isActive = item.classList.contains('active');
      faqItems.forEach(otherItem => otherItem.classList.remove('active'));
      if (!isActive) {
        item.classList.add('active');
      }
    });
  });

  // 6. Smooth Scroll for all internal hash anchors
  document.querySelectorAll('a[href^="#"]').forEach(anchor => {
    anchor.addEventListener('click', function(e) {
      const targetId = this.getAttribute('href');
      if (targetId === '#') return;
      const targetElement = document.querySelector(targetId);
      if (targetElement) {
        e.preventDefault();
        targetElement.scrollIntoView({
          behavior: 'smooth'
        });
      }
    });
  });

  // 7. Interactive Modal Dialog for Download / App Access
  const downloadTriggers = document.querySelectorAll('[data-action="download-app"]');
  const qrModal = document.getElementById('qr-modal');
  const modalClose = document.querySelector('.modal-close');

  if (downloadTriggers.length > 0 && qrModal) {
    downloadTriggers.forEach(btn => {
      btn.addEventListener('click', (e) => {
        e.preventDefault();
        qrModal.classList.add('open');
      });
    });
  }

  if (modalClose && qrModal) {
    modalClose.addEventListener('click', () => qrModal.classList.remove('open'));
    qrModal.addEventListener('click', (e) => {
      if (e.target === qrModal) qrModal.classList.remove('open');
    });
  }

  console.log('🏛️ Plaza Campus Super-App Landing Page Initialized');
});
