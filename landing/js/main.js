/**
 * Plaza Campus Super-App Landing Page JavaScript
 * Features: Multi-property carousel with touch swipe & auto-rotation, scroll animations, mobile drawer, FAQ
 */

document.addEventListener('DOMContentLoaded', () => {
  // 1. Navbar Glass Blur on Scroll
  const navbar = document.getElementById('navbar');
  window.addEventListener('scroll', () => {
    if (navbar) {
      if (window.scrollY > 30) {
        navbar.classList.add('scrolled');
      } else {
        navbar.classList.remove('scrolled');
      }
    }
  });

  // 2. Mobile Navigation Drawer
  const hamburger = document.getElementById('nav-hamburger');
  const mobileDrawer = document.getElementById('mobile-nav-drawer');
  const mobileBackdrop = document.getElementById('mobile-nav-backdrop');
  const mobileClose = document.getElementById('mobile-nav-close');
  const mobileLinks = document.querySelectorAll('.mobile-nav-list a');

  function openMobileNav() {
    if (mobileDrawer) mobileDrawer.classList.add('open');
    if (mobileBackdrop) mobileBackdrop.classList.add('open');
    if (hamburger) hamburger.setAttribute('aria-expanded', 'true');
    document.body.style.overflow = 'hidden';
  }

  function closeMobileNav() {
    if (mobileDrawer) mobileDrawer.classList.remove('open');
    if (mobileBackdrop) mobileBackdrop.classList.remove('open');
    if (hamburger) hamburger.setAttribute('aria-expanded', 'false');
    document.body.style.overflow = '';
  }

  if (hamburger) hamburger.addEventListener('click', () => {
    if (mobileDrawer.classList.contains('open')) closeMobileNav();
    else openMobileNav();
  });
  if (mobileClose) mobileClose.addEventListener('click', closeMobileNav);
  if (mobileBackdrop) mobileBackdrop.addEventListener('click', closeMobileNav);
  mobileLinks.forEach(link => link.addEventListener('click', closeMobileNav));

  // 3. Multi-Property Housing Walkthrough Slider (Touch Swipe + Auto-Slide)
  const propertyTrack = document.getElementById('property-track');
  const propertySlider = document.getElementById('property-slider');
  const prevBtn = document.getElementById('prop-prev-btn');
  const nextBtn = document.getElementById('prop-next-btn');
  const slideCountLabel = document.getElementById('property-slide-count');
  const indicatorDots = document.querySelectorAll('#prop-indicators .property-indicator-dot');

  let currentSlide = 0;
  const totalSlides = 3;
  let autoSlideTimer = null;

  function updateSlider(index) {
    if (index < 0) index = totalSlides - 1;
    if (index >= totalSlides) index = 0;
    currentSlide = index;

    if (propertyTrack) {
      propertyTrack.style.transform = `translateX(-${currentSlide * 100}%)`;
    }

    if (slideCountLabel) {
      slideCountLabel.innerText = `${currentSlide + 1} of ${totalSlides}`;
    }

    indicatorDots.forEach((dot, idx) => {
      const isActive = idx === currentSlide;
      dot.classList.toggle('active', isActive);
      dot.setAttribute('aria-current', isActive ? 'true' : 'false');
    });
  }

  function nextSlide() {
    updateSlider(currentSlide + 1);
  }

  function prevSlide() {
    updateSlider(currentSlide - 1);
  }

  function startAutoSlide() {
    stopAutoSlide();
    if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    autoSlideTimer = setInterval(nextSlide, 5000);
  }

  function stopAutoSlide() {
    if (autoSlideTimer) {
      clearInterval(autoSlideTimer);
      autoSlideTimer = null;
    }
  }

  if (nextBtn) {
    nextBtn.addEventListener('click', () => {
      nextSlide();
      startAutoSlide();
    });
  }

  if (prevBtn) {
    prevBtn.addEventListener('click', () => {
      prevSlide();
      startAutoSlide();
    });
  }

  indicatorDots.forEach((dot) => {
    dot.addEventListener('click', () => {
      const slideIndex = parseInt(dot.getAttribute('data-slide') || '0');
      updateSlider(slideIndex);
      startAutoSlide();
    });
  });

  // Touch Swipe Gesture Detection for Mobile
  let startX = 0;
  let startY = 0;
  let isSwiping = false;

  if (propertySlider) {
    propertySlider.addEventListener('touchstart', (e) => {
      startX = e.touches[0].clientX;
      startY = e.touches[0].clientY;
      isSwiping = true;
      stopAutoSlide();
    }, { passive: true });

    propertySlider.addEventListener('touchmove', (e) => {
      if (!isSwiping) return;
      const currentX = e.touches[0].clientX;
      const currentY = e.touches[0].clientY;
      const diffX = startX - currentX;
      const diffY = startY - currentY;

      // Ensure horizontal swipe
      if (Math.abs(diffX) > Math.abs(diffY) && Math.abs(diffX) > 40) {
        if (diffX > 0) {
          nextSlide();
        } else {
          prevSlide();
        }
        isSwiping = false;
      }
    }, { passive: true });

    propertySlider.addEventListener('touchend', () => {
      isSwiping = false;
      startAutoSlide();
    });

    // Pause on Hover
    propertySlider.addEventListener('mouseenter', stopAutoSlide);
    propertySlider.addEventListener('mouseleave', startAutoSlide);
  }

  startAutoSlide();

  // 4. Scroll-Triggered Reveal Animations (IntersectionObserver)
  const animatedElements = document.querySelectorAll('.animate-on-scroll');
  const observerOptions = {
    root: null,
    rootMargin: '0px 0px -60px 0px',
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

  // 5. Count-up Animation for Statistics
  const statNumbers = document.querySelectorAll('.hero-stat-number');
  let hasAnimatedStats = false;

  const statsObserver = new IntersectionObserver((entries) => {
    entries.forEach(entry => {
      if (entry.isIntersecting && !hasAnimatedStats) {
        hasAnimatedStats = true;
        statNumbers.forEach(stat => {
          const target = parseInt(stat.getAttribute('data-target') || '100');
          const suffix = stat.getAttribute('data-suffix') || '';
          const prefix = stat.getAttribute('data-prefix') || '';
          const duration = 1600;
          const frameDuration = 1000 / 60;
          const totalFrames = Math.round(duration / frameDuration);
          let frame = 0;

          const counter = setInterval(() => {
            frame++;
            const progress = frame / totalFrames;
            const easeProgress = progress * (2 - progress);
            const currentCount = Math.round(target * easeProgress);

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

  const statsRow = document.querySelector('.hero-stats-row');
  if (statsRow) statsObserver.observe(statsRow);

  // 6. Interactive FAQ Accordion
  const faqItems = document.querySelectorAll('.faq-item');
  faqItems.forEach(item => {
    const header = item.querySelector('.faq-header');
    const toggle = () => {
      const isActive = item.classList.contains('active');
      faqItems.forEach(other => {
        other.classList.remove('active');
        other.querySelector('.faq-header').setAttribute('aria-expanded', 'false');
      });
      if (!isActive) {
        item.classList.add('active');
        header.setAttribute('aria-expanded', 'true');
      }
    };
    header.addEventListener('click', toggle);
    header.addEventListener('keydown', event => {
      if (event.key === 'Enter' || event.key === ' ') {
        event.preventDefault();
        toggle();
      }
    });
    header.setAttribute('aria-expanded', item.classList.contains('active') ? 'true' : 'false');
  });

  // 7. QR / Download Modal & PWA Install Prompt
  let deferredPrompt = null;
  window.addEventListener('beforeinstallprompt', (e) => {
    e.preventDefault();
    deferredPrompt = e;
  });

  const downloadBtns = document.querySelectorAll('[data-action="download-app"]');
  const qrModal = document.getElementById('qr-modal');
  const modalClose = document.querySelector('.modal-close');

  if (downloadBtns && qrModal) {
    downloadBtns.forEach(btn => {
      btn.addEventListener('click', async (e) => {
        e.preventDefault();
        if (deferredPrompt) {
          deferredPrompt.prompt();
          const { outcome } = await deferredPrompt.userChoice;
          if (outcome === 'accepted') {
            deferredPrompt = null;
            return;
          }
        }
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

  // 8. Smooth Internal Anchor Scrolling
  document.querySelectorAll('a[href^="#"]').forEach(anchor => {
    anchor.addEventListener('click', function(e) {
      const targetId = this.getAttribute('href');
      if (targetId === '#') return;
      const targetEl = document.querySelector(targetId);
      if (targetEl) {
        e.preventDefault();
        targetEl.scrollIntoView({ behavior: 'smooth' });
      }
    });
  });

  // 9. Smart App & Environment Link Resolver
  // Dynamically adapts app links when running on local development, codespaces, or preview deployments
  const isCustomOrLocal = !window.location.hostname.includes('plazapro.shop') && window.location.hostname !== '';
  if (isCustomOrLocal) {
    document.querySelectorAll('a[href^="https://app.plazapro.shop"], a[href^="https://plazapro.shop/app"]').forEach(link => {
      const originalHref = link.getAttribute('href');
      const relativeHref = originalHref
        .replace('https://app.plazapro.shop', '/app')
        .replace('https://plazapro.shop/app', '/app');
      link.setAttribute('href', relativeHref);
    });
  }
});
