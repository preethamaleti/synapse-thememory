/**
 * MemoryClip — Apple Creative Experience Scripts
 * Synthesized Web Audio Haptic Clicks, Interactive Simulator, 3D Parallax Tilt
 */

document.addEventListener('DOMContentLoaded', () => {
  // =========================================================================
  // 1. Synthesized Web Audio Haptic Clicks (macOS Click Feel)
  // =========================================================================
  let audioCtx = null;
  let soundEnabled = true;

  function initAudio() {
    if (!audioCtx) {
      const AudioContextClass = window.AudioContext || window.webkitAudioContext;
      if (AudioContextClass) {
        audioCtx = new AudioContextClass();
      }
    }
  }

  function playNativeClick(pitch = 850, duration = 0.015) {
    if (!soundEnabled) return;
    initAudio();
    if (!audioCtx) return;

    if (audioCtx.state === 'suspended') {
      audioCtx.resume();
    }

    const osc = audioCtx.createOscillator();
    const gain = audioCtx.createGain();

    osc.type = 'sine';
    osc.frequency.setValueAtTime(pitch, audioCtx.currentTime);
    osc.frequency.exponentialRampToValueAtTime(pitch * 0.4, audioCtx.currentTime + duration);

    gain.gain.setValueAtTime(0.08, audioCtx.currentTime);
    gain.gain.exponentialRampToValueAtTime(0.001, audioCtx.currentTime + duration);

    osc.connect(gain);
    gain.connect(audioCtx.destination);

    osc.start();
    osc.stop(audioCtx.currentTime + duration);
  }

  // =========================================================================
  // 2. Interactive 3D Perspective Tilt on Wallpaper Canvas
  // =========================================================================
  const stage = document.getElementById('wallpaper-stage');
  const hudWindow = document.getElementById('hud-window');

  if (stage && hudWindow) {
    stage.addEventListener('mousemove', (e) => {
      const rect = stage.getBoundingClientRect();
      const x = e.clientX - rect.left - rect.width / 2;
      const y = e.clientY - rect.top - rect.height / 2;

      const rotateX = (-y / rect.height) * 8;
      const rotateY = (x / rect.width) * 8;

      hudWindow.style.transform = `perspective(1000px) rotateX(${rotateX.toFixed(2)}deg) rotateY(${rotateY.toFixed(2)}deg) translateY(-2px)`;
    });

    stage.addEventListener('mouseleave', () => {
      hudWindow.style.transform = 'perspective(1000px) rotateX(0deg) rotateY(0deg) translateY(0px)';
    });
  }

  // =========================================================================
  // 3. Interactive HUD Mockup Items & Filter Tabs
  // =========================================================================
  const sampleItems = [
    {
      id: 1,
      type: 'code',
      badgeClass: 'badge-swift',
      badgeText: 'SWIFT',
      title: 'func performPaste(item: ClipboardItem) { ... }',
      sub: 'Xcode • 2m ago • Swift',
      pinned: true,
      quickKey: '⌘1'
    },
    {
      id: 2,
      type: 'images',
      badgeClass: 'badge-image',
      badgeText: 'IMG',
      title: 'Architecture_Diagram_v2.png (Apple Vision OCR Ready)',
      sub: 'CleanShot X • 14m ago • 480 KB',
      pinned: false,
      quickKey: '⌘2'
    },
    {
      id: 3,
      type: 'links',
      badgeClass: 'badge-link',
      badgeText: 'URL',
      title: 'https://developer.apple.com/documentation/vision',
      sub: 'Safari • 45m ago • Cleaned URL',
      pinned: false,
      quickKey: '⌘3'
    },
    {
      id: 4,
      type: 'code',
      badgeClass: 'badge-swift',
      badgeText: 'SWIFT',
      title: 'struct ContentView: View { @State private var count = 0 }',
      sub: 'VS Code • 1h ago • Swift',
      pinned: true,
      quickKey: '⌘4'
    },
    {
      id: 5,
      type: 'code',
      badgeClass: 'badge-lock',
      badgeText: 'TOKEN',
      title: 'ghp_••••••••••••••••••••••••3a9b',
      sub: 'Terminal • 2h ago • Masked Secret',
      pinned: false,
      quickKey: '⌘5'
    }
  ];

  const hudList = document.getElementById('hud-rows-list');
  const filterButtons = document.querySelectorAll('#hud-tabs .segment-btn');

  let activeFilter = 'all';

  function renderRows() {
    if (!hudList) return;
    hudList.innerHTML = '';

    const filtered = sampleItems.filter(item => {
      if (activeFilter === 'all') return true;
      if (activeFilter === 'pinned') return item.pinned;
      return item.type === activeFilter;
    });

    filtered.forEach((item, index) => {
      const row = document.createElement('div');
      row.className = `hud-row ${index === 0 ? 'selected' : ''}`;
      row.setAttribute('data-id', item.id);

      row.innerHTML = `
        <div class="hud-row-left">
          <span class="hud-icon-badge ${item.badgeClass}">${item.badgeText}</span>
          <div class="hud-row-details">
            <span class="hud-row-title">${escapeHTML(item.title)}</span>
            <span class="hud-row-sub">
              ${escapeHTML(item.sub)}
              ${item.pinned ? '<span class="hud-pin-tag">• Pinned</span>' : ''}
            </span>
          </div>
        </div>
        <span class="hud-row-right">${item.quickKey}</span>
      `;

      row.addEventListener('click', () => {
        playNativeClick(1100, 0.02);
        document.querySelectorAll('.hud-row').forEach(el => el.classList.remove('selected'));
        row.classList.add('selected');
        showToast('Auto-Pasted into active app');
      });

      hudList.appendChild(row);
    });
  }

  filterButtons.forEach(btn => {
    btn.addEventListener('click', () => {
      playNativeClick(950, 0.015);
      filterButtons.forEach(b => b.classList.remove('active'));
      btn.classList.add('active');
      activeFilter = btn.getAttribute('data-filter') || 'all';
      renderRows();
    });
  });

  renderRows();

  // Clicking Keyboard shortcut pill
  const hotkeyTrigger = document.getElementById('hotkey-trigger');
  if (hotkeyTrigger) {
    hotkeyTrigger.addEventListener('click', () => {
      playNativeClick(1200, 0.025);
      if (hudWindow) {
        hudWindow.style.transform = 'scale(0.97)';
        setTimeout(() => {
          hudWindow.style.transform = 'scale(1.02)';
          setTimeout(() => {
            hudWindow.style.transform = 'scale(1)';
          }, 150);
        }, 80);
      }
      showToast('Shortcut: Hold ⌘V for ~350ms');
      if (window.va) {
        window.va('event', { name: 'test_shortcut_click' });
      }
    });
  }

  // =========================================================================
  // 4. Creative Interactive Simulator Engine
  // =========================================================================
  const simScenarios = {
    url: {
      app: 'Safari • Clean URL Transformation',
      icon: '🔗',
      status: 'Stripped in 0.8ms',
      raw: 'https://store.apple.com/us/buy-mac/mac-studio?utm_source=twitter&utm_medium=social&utm_campaign=launch&fbclid=IwAR29e083j4',
      cleaned: 'https://store.apple.com/us/buy-mac/mac-studio',
      banner: '✓ Removed 4 tracking query parameters (?utm_source, ?fbclid, etc.)'
    },
    ocr: {
      app: 'CleanShot X • Apple Vision OCR',
      icon: '🖼️',
      status: 'Scanned locally in 14.2ms',
      raw: '[Screenshot_2026-09-14_at_10.42.18_AM.png]',
      cleaned: `// Extracted text via Apple Vision on-device:\nlet config = Configuration(\n    endpoint: "https://api.synapse.internal",\n    maxCacheSizeMB: 200\n)`,
      banner: '✓ 100% On-Device Vision recognition • Instant SQLite search indexing'
    },
    code: {
      app: 'Xcode / VS Code • Syntax Intelligence',
      icon: '⚡',
      status: 'Recognized in 0.4ms',
      banner: '✓ Scored language detection: Disambiguates syntax tokens instantly without external APIs',
      languages: {
        swift: {
          name: 'Swift',
          raw: `func calculateTax(income: Double, rate: Double) -> Double {\n    print("Processing calculation...")\n    return income * rate\n}`,
          cleaned: `// Accurately identified as SWIFT\n// Resolved print() token conflict with Swift syntax weight\nfunc calculateTax(income: Double, rate: Double) -> Double {\n    return income * rate\n}`,
          badge: 'SWIFT'
        },
        python: {
          name: 'Python',
          raw: `def process_telemetry(data: dict) -> None:\n    print(f"Reading {len(data)} records")\n    for key, val in data.items():\n        yield key, val`,
          cleaned: `# Accurately identified as PYTHON\n# Indentation & keyword hierarchy verified on-device\ndef process_telemetry(data: dict) -> None:\n    for key, val in data.items():\n        yield key, val`,
          badge: 'PYTHON'
        },
        typescript: {
          name: 'TypeScript',
          raw: `interface ClipboardRecord {\n  readonly id: string;\n  timestamp: number;\n  tags?: string[];\n}`,
          cleaned: `// Accurately identified as TYPESCRIPT\n// Type contracts indexed for developer search\ninterface ClipboardRecord {\n  readonly id: string;\n  timestamp: number;\n  tags?: string[];\n}`,
          badge: 'TYPESCRIPT'
        },
        rust: {
          name: 'Rust',
          raw: `pub fn fetch_entry(key: &str) -> Result<Option<String>, CacheError> {\n    let cache = LOCK.read().unwrap();\n    Ok(cache.get(key).cloned())\n}`,
          cleaned: `// Accurately identified as RUST\n// Memory-safety borrow semantics & Result types identified\npub fn fetch_entry(key: &str) -> Result<Option<String>, CacheError> {\n    let cache = LOCK.read().unwrap();\n    Ok(cache.get(key).cloned())\n}`,
          badge: 'RUST'
        },
        sql: {
          name: 'SQL',
          raw: `SELECT id, title, content, created_at\nFROM clipboard_history\nWHERE is_pinned = 1\nORDER BY created_at DESC LIMIT 50;`,
          cleaned: `-- Accurately identified as SQL\n-- Relational query syntax recognized for instant database snippets\nSELECT id, title, content, created_at\nFROM clipboard_history\nWHERE is_pinned = 1\nORDER BY created_at DESC LIMIT 50;`,
          badge: 'SQL'
        }
      }
    },
    secret: {
      app: 'Terminal • Credential Masking',
      icon: '🔒',
      status: 'Masked in 0.2ms',
      raw: 'ghp_EXAMPLETOKEN00000000000000000000000000',
      cleaned: 'ghp_••••••••••••••••••••••••••••••••••••0000',
      banner: '✓ Token masked on display & omitted from SQLite search index'
    }
  };

  const simCards = document.querySelectorAll('.trigger-card');
  const simAppName = document.getElementById('sim-app-name');
  const simIcon = document.getElementById('sim-icon');
  const simStatus = document.getElementById('sim-status');
  const simOutput = document.getElementById('sim-output-content');
  const simBannerText = document.getElementById('sim-banner-text');
  const simPasteBtn = document.getElementById('sim-paste-btn');
  const simCopyNativeBtn = document.getElementById('sim-copy-native-btn');

  let activeSim = 'url';
  let activeCodeLang = 'swift';
  let currentOutputText = '';

  function updateSimulation(key) {
    const data = simScenarios[key];
    if (!data) return;

    simCards.forEach(c => c.classList.remove('active'));
    const targetCard = document.getElementById(`sim-card-${key}`);
    if (targetCard) targetCard.classList.add('active');

    if (simAppName) simAppName.textContent = data.app;
    if (simIcon) simIcon.textContent = data.icon;
    if (simStatus) simStatus.textContent = data.status;
    if (simBannerText) simBannerText.textContent = data.banner;

    if (simOutput) {
      simOutput.style.opacity = '0.3';
      setTimeout(() => {
        if (key === 'code') {
          const langData = data.languages[activeCodeLang] || data.languages.swift;
          currentOutputText = langData.cleaned;

          const langPills = Object.keys(data.languages).map(langKey => {
            const isSel = langKey === activeCodeLang;
            return `<button class="lang-btn ${isSel ? 'active' : ''}" data-lang="${langKey}">${data.languages[langKey].name}</button>`;
          }).join('');

          simOutput.innerHTML = `
            <div class="lang-switcher-bar">
              <span style="color: var(--text-tertiary); font-size: 11px; text-transform: uppercase; letter-spacing: 0.05em; font-weight: 600;">Choose Syntax:</span>
              <div class="lang-pills">${langPills}</div>
            </div>
            <div style="color: var(--text-tertiary); margin-bottom: 6px; font-size: 11px;">RAW SNIPPET COPIED:</div>
            <div style="color: var(--text-secondary); margin-bottom: 12px; font-family: ui-monospace, SFMono-Regular, Menlo, monospace; font-size: 11.5px; white-space: pre-wrap; line-height: 1.5; background: rgba(0,0,0,0.02); padding: 8px 10px; border-radius: 6px;">${escapeHTML(langData.raw)}</div>
            <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 6px;">
              <span style="color: #6366f1; font-size: 11px; font-weight: 600; text-transform: uppercase; letter-spacing: 0.04em;">IDENTIFIED BY SYNAPSE:</span>
              <span style="background: rgba(99, 102, 241, 0.1); color: #6366f1; font-size: 10px; font-weight: 700; padding: 2px 8px; border-radius: 999px;">${langData.badge}</span>
            </div>
            <div style="color: var(--text-headline); font-weight: 500; font-family: ui-monospace, SFMono-Regular, Menlo, monospace; font-size: 12px; white-space: pre-wrap; line-height: 1.5; background: rgba(99, 102, 241, 0.03); padding: 10px; border-radius: 6px; border: 1px solid rgba(99, 102, 241, 0.15);">${escapeHTML(langData.cleaned)}</div>
          `;

          // Add click listeners to language selector pills
          simOutput.querySelectorAll('.lang-btn').forEach(btn => {
            btn.addEventListener('click', (e) => {
              e.stopPropagation();
              playNativeClick(950, 0.015);
              activeCodeLang = btn.getAttribute('data-lang');
              updateSimulation('code');
            });
          });
        } else {
          currentOutputText = data.cleaned;
          simOutput.innerHTML = `
            <div style="color: var(--text-tertiary); margin-bottom: 8px; font-size: 11px;">ORIGINAL COPIED:</div>
            <div style="color: var(--text-secondary); margin-bottom: 14px; word-break: break-all; font-size: 12px;">${escapeHTML(data.raw)}</div>
            <div style="color: var(--apple-blue); margin-bottom: 8px; font-size: 11px; font-weight: 600;">TRANSFORMED BY SYNAPSE:</div>
            <div style="color: var(--text-headline); font-weight: 600; white-space: pre-wrap; word-break: break-all;">${escapeHTML(data.cleaned)}</div>
          `;
        }
        simOutput.style.opacity = '1';
      }, 100);
    }
  }

  simCards.forEach(card => {
    card.addEventListener('click', () => {
      playNativeClick(850, 0.015);
      const key = card.getAttribute('data-sim');
      if (key) {
        activeSim = key;
        updateSimulation(key);
      }
    });
  });

  if (simPasteBtn) {
    simPasteBtn.addEventListener('click', () => {
      playNativeClick(1300, 0.02);
      showToast('Simulated auto-paste: Transformed content ready in active app');
    });
  }

  if (simCopyNativeBtn) {
    simCopyNativeBtn.addEventListener('click', async () => {
      playNativeClick(1400, 0.025);
      try {
        await navigator.clipboard.writeText(currentOutputText);
        showToast('Copied to Mac clipboard! Synapse caught it live ⚡');
      } catch (err) {
        const ta = document.createElement('textarea');
        ta.value = currentOutputText;
        document.body.appendChild(ta);
        ta.select();
        document.execCommand('copy');
        document.body.removeChild(ta);
        showToast('Copied to Mac clipboard! Synapse caught it live ⚡');
      }
    });
  }

  updateSimulation('url');

  // =========================================================================
  // 5. Terminal Command Copy
  // =========================================================================
  const copyBtn = document.getElementById('copy-cmd-btn');
  const termCmd = document.getElementById('terminal-cmd');

  if (copyBtn && termCmd) {
    copyBtn.addEventListener('click', async () => {
      playNativeClick(1000, 0.015);
      const cmdText = termCmd.textContent.trim();
      try {
        await navigator.clipboard.writeText(cmdText);
        showToast('Command copied to clipboard');
      } catch (err) {
        const textarea = document.createElement('textarea');
        textarea.value = cmdText;
        document.body.appendChild(textarea);
        textarea.select();
        document.execCommand('copy');
        document.body.removeChild(textarea);
        showToast('Command copied to clipboard');
      }
    });
  }

  // =========================================================================
  // 6. Netlify Telemetry & Download Tracking
  // =========================================================================
  const downloadTriggers = document.querySelectorAll('.track-download, #hero-download, #nav-download');
  downloadTriggers.forEach(btn => {
    btn.addEventListener('click', async () => {
      playNativeClick(1200, 0.02);
      showToast('Downloading Synapse for macOS (v1.0.0)...');

      // Record download telemetry
      try {
        if (window.va) {
          window.va('event', { name: 'download_dmg' });
        }
        // 1. Try serverless endpoint
        fetch('/api/download?direct=true', { method: 'POST', mode: 'no-cors' }).catch(() => {});
        // 2. Also record in cloud counter
        fetch('https://countapi.mileshilliard.com/api/v1/hit/synapse_downloads_preetham', { mode: 'no-cors' }).catch(() => {});
      } catch (e) {
        console.warn('Telemetry beacon dispatched', e);
      }
    });
  });

  // =========================================================================
  // 7. Apple Clean FAQ Accordion
  // =========================================================================
  const faqRows = document.querySelectorAll('.apple-faq-row');
  faqRows.forEach(row => {
    const titleBar = row.querySelector('.faq-title-bar');
    if (titleBar) {
      titleBar.addEventListener('click', () => {
        playNativeClick(800, 0.01);
        const isOpen = row.classList.contains('open');
        faqRows.forEach(r => r.classList.remove('open'));
        if (!isOpen) {
          row.classList.add('open');
        }
      });
    }
  });

  // =========================================================================
  // 8. Minimalist Toast Notification
  // =========================================================================
  const toast = document.getElementById('minimal-toast');
  let toastTimer = null;

  function showToast(message) {
    if (!toast) return;
    toast.textContent = message;
    toast.classList.add('visible');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => {
      toast.classList.remove('visible');
    }, 2200);
  }

  // =========================================================================
  // 9. Silent Secret Trigger (Triple-click logo -> type password -> show just count)
  // =========================================================================
  const brandLink = document.getElementById('brand-link');
  const secretPill = document.getElementById('secret-metric-pill');
  const secretVal = document.getElementById('secret-metric-val');

  let logoClicks = 0;
  let logoTimer = null;
  let isSecretArmed = false;
  let armTimer = null;
  let secretBuffer = '';
  let pillDismissTimer = null;

  function formatCompactNumber(num) {
    const val = Number(num) || 0;
    return new Intl.NumberFormat('en-US', {
      notation: 'compact',
      compactDisplay: 'short',
      maximumFractionDigits: 1
    }).format(val);
  }

  // 1. Triple click logo: NOTHING pops up, silently arms keyboard listener
  if (brandLink) {
    brandLink.addEventListener('click', (e) => {
      logoClicks++;
      clearTimeout(logoTimer);
      logoTimer = setTimeout(() => { logoClicks = 0; }, 450);

      if (logoClicks >= 3) {
        e.preventDefault();
        logoClicks = 0;
        isSecretArmed = true;
        secretBuffer = '';
        clearTimeout(armTimer);
        // Silently listen for 15 seconds; if no password entered, disarms quietly
        armTimer = setTimeout(() => { isSecretArmed = false; secretBuffer = ''; }, 15000);
      }
    });
  }

  // 2. Silent Keyboard Listener: user types password (e.g. "synapse" or "synapse2026")
  window.addEventListener('keydown', async (e) => {
    // Ignore input if user is in an input field or textarea
    if (e.target.tagName === 'INPUT' || e.target.tagName === 'TEXTAREA') return;

    // Buffer printable characters
    if (e.key && e.key.length === 1) {
      secretBuffer += e.key.toLowerCase();
      if (secretBuffer.length > 30) {
        secretBuffer = secretBuffer.slice(-20);
      }

      // Check if password matched (only if armed by triple-click or direct secret typed)
      const matched = secretBuffer.endsWith('synapse') || secretBuffer.endsWith('synapse2026');
      if (matched && isSecretArmed) {
        isSecretArmed = false;
        secretBuffer = '';
        clearTimeout(armTimer);
        playNativeClick(1200, 0.025);

        // Fetch download count host-agnostically
        let rawCount = 0;
        try {
          // 1. Universal cloud count (works on any deployment service)
          const res = await fetch('https://countapi.mileshilliard.com/api/v1/get/synapse_downloads_preetham');
          if (res.ok) {
            const data = await res.json();
            rawCount = typeof data.value === 'number' ? data.value : (data.count || 0);
          }
        } catch (err) {}

        // 2. Fallback to local serverless if available
        if (!rawCount) {
          try {
            const localRes = await fetch('/api/metrics?key=synapse2026');
            if (localRes.ok) {
              const localData = await localRes.json();
              rawCount = localData.totalDownloads || 0;
            }
          } catch (err) {}
        }

        // Display JUST the formatted download number (e.g. 42, 1.5K, 1.1M)
        if (secretVal) {
          secretVal.textContent = formatCompactNumber(rawCount);
        }
        if (secretPill) {
          secretPill.classList.add('visible');
          clearTimeout(pillDismissTimer);
          // Gently disappears after 4.5 seconds
          pillDismissTimer = setTimeout(() => {
            secretPill.classList.remove('visible');
          }, 4500);
        }
      }
    }
  });

  // Clicking the badge immediately dismisses it
  if (secretPill) {
    secretPill.addEventListener('click', () => {
      secretPill.classList.remove('visible');
    });
  }

  // =========================================================================
  // 9. Mobile Navigation Drawer Toggle
  // =========================================================================
  const mobileNavToggle = document.getElementById('mobile-nav-toggle');
  const mobileNavDrawer = document.getElementById('mobile-nav-drawer');
  const mobileLinks = document.querySelectorAll('.mobile-nav-link');

  if (mobileNavToggle && mobileNavDrawer) {
    mobileNavToggle.addEventListener('click', () => {
      const isOpen = mobileNavDrawer.classList.toggle('open');
      mobileNavToggle.classList.toggle('open', isOpen);
      playNativeClick(800, 0.015);
    });

    mobileLinks.forEach(link => {
      link.addEventListener('click', () => {
        mobileNavDrawer.classList.remove('open');
        mobileNavToggle.classList.remove('open');
      });
    });
  }

  function escapeHTML(str) {
    return str
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#039;');
  }
});
