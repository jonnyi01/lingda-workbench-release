(() => {
  const $ = (selector, root = document) => root.querySelector(selector);
  const $$ = (selector, root = document) => Array.from(root.querySelectorAll(selector));

  /* ---------- 产品实景切换 ---------- */
  const captions = {
    canvas: '14 个模块自由连线，制作路线一眼看清',
    studio: '同版预览、局部返修，改第 2 镜不用重来',
    delivery: '成片 / 封面 / 标题 / 工程，一次交付',
  };
  const tabs = $$('.shot-tab');
  const shots = new Map($$('.device-screen .shot').map((img) => [img.dataset.shot, img]));
  const caption = $('#shotCaption');

  function setShot(name) {
    if (!shots.has(name)) return;
    shots.forEach((img, key) => img.classList.toggle('is-active', key === name));
    tabs.forEach((tab) => tab.setAttribute('aria-selected', String(tab.dataset.shot === name)));
    if (caption) caption.textContent = captions[name] || '';
  }

  tabs.forEach((tab) => {
    tab.addEventListener('click', () => setShot(tab.dataset.shot));
  });

  /* ---------- 一键复制 ---------- */
  const copyTexts = {
    install: '把 https://github.com/jonnyi01/lingda-workbench-release 发给 Codex，说：帮我安装并启动这个工作台。',
    update: '把同一个仓库链接发给 Codex，说：帮我无损更新工作台，保留 data/ 工程和素材。',
  };
  const copyStatus = $('#copyStatus');

  async function writeClipboard(text) {
    if (navigator.clipboard && window.isSecureContext) {
      try {
        await navigator.clipboard.writeText(text);
        return true;
      } catch {
        /* 落到 execCommand */
      }
    }
    const area = document.createElement('textarea');
    area.value = text;
    area.setAttribute('readonly', '');
    area.style.position = 'fixed';
    area.style.left = '-9999px';
    area.style.top = '0';
    document.body.appendChild(area);
    area.select();
    let ok = false;
    try {
      ok = document.execCommand('copy');
    } catch {
      ok = false;
    }
    document.body.removeChild(area);
    return ok;
  }

  $$('.copy-btn').forEach((button) => {
    const original = button.textContent;
    button.addEventListener('click', async () => {
      const text = copyTexts[button.dataset.copy];
      if (!text) return;
      const ok = await writeClipboard(text);
      button.textContent = ok ? '已复制' : '请手动复制';
      button.classList.toggle('copied', ok);
      if (copyStatus) copyStatus.textContent = ok ? '安装口令已复制' : '复制失败，请手动选择口令';
      window.setTimeout(() => {
        button.textContent = original;
        button.classList.remove('copied');
      }, 1800);
    });
  });

  /* ---------- 移动端菜单 ---------- */
  const nav = $('#nav');
  const toggle = $('.nav-toggle');
  const menu = $('#navMenu');
  if (nav && toggle && menu) {
    const setOpen = (open) => {
      nav.classList.toggle('menu-open', open);
      toggle.setAttribute('aria-expanded', String(open));
      toggle.setAttribute('aria-label', open ? '关闭菜单' : '打开菜单');
    };
    toggle.addEventListener('click', () => setOpen(!nav.classList.contains('menu-open')));
    $$('a', menu).forEach((link) => link.addEventListener('click', () => setOpen(false)));
    document.addEventListener('keydown', (event) => {
      if (event.key === 'Escape') setOpen(false);
    });
  }

  /* ---------- 滚动显现 ---------- */
  const previewMode = new URLSearchParams(location.search).get('preview');
  if (previewMode) document.body.classList.add('is-preview');
  const reveals = $$('.reveal');

  if (previewMode || !('IntersectionObserver' in window)) {
    reveals.forEach((el) => el.classList.add('is-visible'));
  } else {
    const observer = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          entry.target.classList.add('is-visible');
          observer.unobserve(entry.target);
        }
      });
    }, { rootMargin: '0px 0px -8% 0px', threshold: 0.12 });
    reveals.forEach((el) => observer.observe(el));
  }

  /* ---------- 预览辅助：?preview=mid 自动定位核心能力 ---------- */
  if (previewMode === 'mid') {
    const target = $('#capabilities');
    if (target) {
      const scroll = () => {
        const top = target.getBoundingClientRect().top + window.scrollY - 78;
        window.scrollTo(0, Math.max(0, top));
      };
      if (document.readyState === 'complete') scroll();
      else window.addEventListener('load', scroll, { once: true });
    }
  }
})();
