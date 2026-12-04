// App instalável (PWA): registra o service worker e oferece o botão "Instalar app".
(function () {
  'use strict';

  var seguro = location.protocol === 'https:' || location.hostname === 'localhost';
  if ('serviceWorker' in navigator && seguro) {
    window.addEventListener('load', function () {
      navigator.serviceWorker.register('sw.js').catch(function (err) {
        console.warn('[PWA] service worker não registrado:', err);
      });
    });
  }

  var instalado = window.matchMedia('(display-mode: standalone)').matches || window.navigator.standalone === true;
  var ua = navigator.userAgent || '';
  var ehIOS = /iPad|iPhone|iPod/.test(ua) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  var pedidoInstalacao = null;
  var botao = null;

  function mostrarInstrucoesIOS() {
    var overlay = document.createElement('div');
    overlay.className = 'pwa-overlay';
    overlay.setAttribute('role', 'dialog');
    overlay.setAttribute('aria-modal', 'true');
    overlay.setAttribute('aria-labelledby', 'pwa-titulo');
    overlay.innerHTML =
      '<div class="pwa-sheet">' +
        '<h2 id="pwa-titulo">Instalar no iPhone ou iPad</h2>' +
        '<ol>' +
          '<li>Abra este site no <strong>Safari</strong>.</li>' +
          '<li>Toque no botão <strong>Compartilhar</strong> (o quadrado com a seta para cima).</li>' +
          '<li>Escolha <strong>Adicionar à Tela de Início</strong> e confirme.</li>' +
        '</ol>' +
        '<button type="button">Entendi</button>' +
      '</div>';
    function fechar() { overlay.remove(); }
    overlay.addEventListener('click', function (e) { if (e.target === overlay) fechar(); });
    overlay.querySelector('button').addEventListener('click', fechar);
    document.body.appendChild(overlay);
    overlay.querySelector('button').focus();
  }

  function criarBotao() {
    if (botao || instalado) return;
    var rodape = document.querySelector('#account-menu') || document.querySelector('.sidebar-footer');
    if (!rodape) return;
    botao = document.createElement('button');
    botao.type = 'button';
    botao.className = 'sidebar-btn';
    botao.id = 'btn-install-app';
    botao.innerHTML =
      '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true">' +
      '<rect x="7" y="2" width="10" height="20" rx="2"/><path d="M12 7v7M9 11l3 3 3-3"/></svg>' +
      '<span>Instalar app</span>';
    botao.addEventListener('click', function () {
      if (pedidoInstalacao) {
        pedidoInstalacao.prompt();
        pedidoInstalacao.userChoice.finally(function () { pedidoInstalacao = null; });
      } else if (ehIOS) {
        mostrarInstrucoesIOS();
      }
    });
    rodape.insertBefore(botao, rodape.firstChild);
  }

  // Android, Chrome e Edge no PC avisam quando o site pode ser instalado.
  window.addEventListener('beforeinstallprompt', function (e) {
    e.preventDefault();
    pedidoInstalacao = e;
    criarBotao();
  });

  window.addEventListener('appinstalled', function () {
    instalado = true;
    pedidoInstalacao = null;
    if (botao) { botao.remove(); botao = null; }
  });

  // No iPhone e iPad não existe esse aviso: o botão mostra o passo a passo.
  if (ehIOS && !instalado) {
    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', criarBotao);
    else criarBotao();
  }
})();
