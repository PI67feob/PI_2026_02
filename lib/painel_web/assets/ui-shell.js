(function () {
  var btn = document.getElementById('btn-menu-mobile');
  var menu = document.getElementById('menu-mobile-painel');
  var backdrop = document.getElementById('menu-mobile-backdrop');

  if (!btn || !menu) {
    return;
  }

  var iconOpen = btn.querySelector('[data-icon="open"]');
  var iconClose = btn.querySelector('[data-icon="close"]');

  function setMenuOpen(open) {
    btn.setAttribute('aria-expanded', open ? 'true' : 'false');
    btn.setAttribute('aria-label', open ? 'Fechar menu de navegação' : 'Abrir menu de navegação');
    menu.hidden = !open;
    if (backdrop) {
      backdrop.hidden = !open;
    }
    if (iconOpen && iconClose) {
      iconOpen.style.display = open ? 'none' : 'block';
      iconClose.style.display = open ? 'block' : 'none';
    }
  }

  btn.addEventListener('click', function () {
    setMenuOpen(menu.hidden);
  });

  if (backdrop) {
    backdrop.addEventListener('click', function () {
      setMenuOpen(false);
    });
  }

  menu.querySelectorAll('a').forEach(function (link) {
    link.addEventListener('click', function () {
      setMenuOpen(false);
    });
  });

  document.addEventListener('keydown', function (event) {
    if (event.key === 'Escape' && !menu.hidden) {
      setMenuOpen(false);
      btn.focus();
    }
  });

  var mq = window.matchMedia('(min-width: 66rem)');
  function onBreakpointChange(e) {
    if (e.matches && !menu.hidden) {
      setMenuOpen(false);
    }
  }
  if (mq.addEventListener) {
    mq.addEventListener('change', onBreakpointChange);
  } else if (mq.addListener) {
    mq.addListener(onBreakpointChange);
  }
})();
