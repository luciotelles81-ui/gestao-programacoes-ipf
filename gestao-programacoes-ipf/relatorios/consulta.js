/**
 * Consulta: Manual Presbiteriano (ed. 2025) e Regulamento para Confecção de Atas, abertos dentro do sistema.
 * Rota #/consulta (opcional: #/consulta/<fonte>/<página>). Só quem entrou no sistema consulta.
 * Os PDFs NÃO ficam no site: a Mesa anexa cada um uma vez (vira um documento do acervo, seção
 * "Estatuto, regimento e normas") e o arquivo é lido pela API com a sessão do usuário, como os demais documentos.
 * As páginas de cada artigo vêm de base-legal.js (o mesmo índice usado nas críticas das atas e nos pareceres).
 */
(function () {
  const A = () => window.IPB_APP;
  const B = () => window.IPB_BASE_LEGAL;
  const ASSUNTOS_REG = ['', 'Objetivo do regulamento', 'Livro de atas: capa e rubricas', 'Termos de abertura e de encerramento', 'Troca de livro',
    'Livro manuscrito', 'Livro digital: folha, margens, fonte, parágrafo e notas de rodapé', 'Resumos e notas de rodapé obrigatórios', 'Armazenamento e encadernação',
    'Tabelas e gráficos', 'Conteúdo obrigatório das atas', 'Observações dos concílios superiores', 'Atas do Conselho (profissão de fé, atos pastorais, eleições, disciplina)',
    'Sem entrelinhas, emendas ou rasuras', 'Abreviações permitidas', 'Auto de correção, emenda ou acréscimo', 'Presidente-Secretário e secretário ad hoc',
    'Estatística anual no livro do Conselho', 'Divisão do texto em itens', 'Transcrição de documentos', 'Numeração das páginas',
    'Alteração do regulamento', 'Nulidade do que contrariar a CI/IPB', 'O que este regulamento substitui', 'Revogações'];
  let visor = null; // { fonte, pagina, rotulo }
  const urls = {};  // id do documento → URL local (blob) do PDF já aberto nesta sessão

  const docsAcervo = () => ((A().S.d && A().S.d.reuniao) || []).filter(x => x.tipo === 'documento' && x.secao === 'institucional' && x.arquivo);
  // documento do acervo que guarda o PDF da fonte (o mais recente, se houver mais de um)
  function docDe(fonte) {
    const b = B().BIBLIOTECA.find(x => x.id === fonte);
    if (!b) return null;
    return docsAcervo().filter(d => b.padrao.test(d.titulo || '') && /pdf/i.test((d.arquivo && (d.arquivo.tipo || d.arquivo.nome)) || ''))
      .sort((x, y) => String(y.updatedAt || '').localeCompare(String(x.updatedAt || '')))[0] || null;
  }
  const docId = fonte => (docDe(fonte) || {}).id || '';
  async function urlDe(fonte) {
    const d = docDe(fonte);
    if (!d) return '';
    if (!urls[d.id]) {
      const x = await A().api({ action: 'reuniao', op: 'arquivo', id: d.id });
      const blob = x.blob || await (await fetch(x.dados)).blob();
      urls[d.id] = URL.createObjectURL(blob.type === 'application/pdf' ? blob : new Blob([blob], { type: 'application/pdf' }));
    }
    return urls[d.id];
  }
  const podeAnexar = () => { const u = A().S.user; return !!u && !u.igrejaId && (A().isAdmin() || (Array.isArray(((A().S.d.reuniao || []).find(x => x.tipo === 'cfg') || {}).secretarios) && ((A().S.d.reuniao || []).find(x => x.tipo === 'cfg') || {}).secretarios.includes(u.id))); };
  async function anexar(fonte, file) {
    const b = B().BIBLIOTECA.find(x => x.id === fonte);
    if (!/pdf$/i.test(file.type) && !/\.pdf$/i.test(file.name)) return A().toast('Envie o arquivo em PDF.', true);
    if (file.size > 15e6) return A().toast('O arquivo passa de 15 MB.', true);
    const ex = docDe(fonte);
    const r = ex ? { item: ex } : await A().acao(() => A().api({ action: 'reuniao', op: 'salvar', tipo: 'documento', item: { titulo: b.tituloDoc, secao: 'institucional', tipoDoc: 'Norma', reuniaoId: '', ano: '', restrito: false, resumo: b.descricao } }));
    if (!r) return;
    const ok = await A().acao(async () => A().api({ action: 'reuniao', op: 'enviar_arquivo', id: r.item.id, nome: file.name, dados: await A().lerArquivo(file) }), b.titulo + ' anexado.');
    if (ok) { delete urls[r.item.id]; await A().recarregar(); render([]); }
  }

  function render(a) {
    const { esc, shell, head, $, $$ } = A();
    const BL = B();
    if (a && a[0] && BL.BIBLIOTECA.some(b => b.id === a[0])) visor = { fonte: a[0], pagina: Number(a[1]) || null, rotulo: '' };
    const docs = Object.keys(BL.DOCS);
    const linhaReg = n => {
      const c = { documento: 'Regulamento de Atas', artigo: String(n) };
      const onde = BL.ondeEncontrar(c);
      return `<tr><td class="num">Art. ${n}</td><td>${esc(ASSUNTOS_REG[n] || '')}</td>${['manual', 'regulamento'].map(f => { const o = onde.find(x => x.fonte === f); return `<td class="num">${o ? `<button class="btn sm ghost" data-ver="${f}" data-p="${o.pagina}" data-r="${esc(BL.referencia(c))}">p. ${o.pagina}</button>` : '–'}</td>`; }).join('')}</tr>`;
    };
    const cartao = b => {
      const d = docDe(b.id);
      return `<div class="card"><div class="card-head"><div><h2 style="margin:0">${esc(b.titulo)}</h2><span class="small muted">${esc(b.edicao)}</span></div></div>
        <p class="small" style="margin:6px 0 10px">${esc(b.descricao)}</p>
        ${d ? `<div class="row-wrap"><button class="btn primary sm" data-ver="${b.id}" data-p="">Abrir aqui</button><button class="btn sm" data-aba="${b.id}">Abrir em outra aba</button></div>`
          : `<p class="small" style="margin:0 0 8px;color:var(--warn)">O PDF ainda não foi anexado ao sistema.${podeAnexar() ? '' : ' Peça à Mesa para anexá-lo.'}</p>`}
        ${podeAnexar() ? `<label class="btn sm ghost" style="margin-top:8px">${d ? 'Trocar o PDF' : 'Anexar o PDF'}<input type="file" accept="application/pdf,.pdf" data-anexar="${b.id}" hidden></label>` : ''}</div>`;
    };
    const html = head('Consulta: Manual e Regulamento', 'O Manual Presbiteriano mais atual e o Regulamento para Confecção de Atas, para consultar durante o exame das atas e a redação dos pareceres. Só quem entra no sistema tem acesso.') + `
      <div class="grid g2">${BL.BIBLIOTECA.map(cartao).join('')}</div>
      <div class="card"><div class="section-title" style="margin-top:0">Encontrar um artigo</div>
        <form id="fArt" class="filters" style="margin:0;align-items:flex-end">
          <div class="field"><label for="cDoc">Documento</label><select id="cDoc">${docs.map(k => `<option value="${esc(k)}" ${k === 'Regulamento de Atas' ? 'selected' : ''}>${esc(k)} · ${esc(BL.DOCS[k].nome)}</option>`).join('')}</select></div>
          <div class="field" style="max-width:110px"><label for="cArt">Artigo</label><input type="number" id="cArt" min="1" inputmode="numeric" placeholder="ex.: 10" required></div>
          <div class="field" style="max-width:150px"><label for="cPar">Parágrafo <span class="help">opcional</span></label><input type="text" id="cPar" placeholder="ex.: 2 ou único"></div>
          <div class="field" style="max-width:120px"><label for="cInc">Inciso <span class="help">opcional</span></label><input type="text" id="cInc" placeholder="ex.: II"></div>
          <button class="btn primary">Mostrar</button></form>
        <div id="cRes" class="small" style="margin-top:10px" aria-live="polite"></div></div>
      <div class="card" id="cVisor" hidden><div class="card-head"><h3 id="cVisTit" style="margin:0"></h3><div class="actions"><button class="btn sm" id="cVisAba">Abrir em outra aba</button><button class="btn sm ghost" id="cVisFechar">Fechar</button></div></div>
        <p class="small muted" id="cVisMsg" style="margin:0 0 6px"></p>
        <div class="pdf-view"><iframe id="cFrame" title="Documento para consulta" style="width:100%;height:75vh;border:1px solid var(--line);border-radius:8px"></iframe></div></div>
      <div class="card"><div class="section-title" style="margin-top:0">Índice do Regulamento para Confecção de Atas</div>
        <p class="small muted" style="margin-top:0">Página em que cada artigo começa. Parágrafos e incisos podem continuar na página seguinte: nas críticas das atas o sistema já aponta a página exata do parágrafo e do inciso.</p>
        <div class="tbl-wrap"><table><thead><tr><th>Artigo</th><th>Assunto</th><th class="num">Manual 2025</th><th class="num">Regulamento (PDF)</th></tr></thead><tbody>${ASSUNTOS_REG.slice(1).map((x, i) => linhaReg(i + 1)).join('')}</tbody></table></div></div>`;
    shell('consulta', html);
    let atual = '';
    const abrir = async (fonte, pagina, rotulo) => {
      visor = { fonte, pagina: pagina || null, rotulo: rotulo || '' };
      const b = BL.BIBLIOTECA.find(x => x.id === fonte);
      $('#cVisor').hidden = false;
      $('#cVisTit').textContent = b.titulo + (pagina ? ' · p. ' + pagina : '') + (rotulo ? ' · ' + rotulo : '');
      $('#cVisMsg').textContent = '';
      const fr = $('#cFrame');
      fr.src = 'about:blank';
      $('#cVisor').scrollIntoView({ behavior: 'smooth', block: 'start' });
      if (!docDe(fonte)) { atual = ''; $('#cVisMsg').textContent = 'O PDF deste documento ainda não foi anexado ao sistema.'; return; }
      $('#cVisMsg').textContent = 'Abrindo…';
      try {
        const u = await urlDe(fonte);
        atual = u + (pagina ? '#page=' + b.pdf(pagina) : '');
        $('#cVisMsg').textContent = '';
        setTimeout(() => { fr.src = atual; }, 30);
      } catch (e) { $('#cVisMsg').textContent = e.message || String(e); }
    };
    const outraAba = async (fonte, pagina) => {
      const w = window.open('', '_blank');
      try { const b = BL.BIBLIOTECA.find(x => x.id === fonte); const u = await urlDe(fonte); if (!u) throw new Error('O PDF ainda não foi anexado.'); const dest = u + (pagina ? '#page=' + b.pdf(pagina) : ''); if (w) w.location.href = dest; else location.href = dest; }
      catch (e) { if (w) w.close(); A().toast(e.message || String(e), true); }
    };
    $$('[data-ver]').forEach(b => b.onclick = () => abrir(b.getAttribute('data-ver'), Number(b.getAttribute('data-p')) || null, b.getAttribute('data-r') || ''));
    $$('[data-aba]').forEach(b => b.onclick = () => outraAba(b.getAttribute('data-aba'), null));
    $$('[data-anexar]').forEach(i => i.onchange = e => { const f = e.target.files[0]; if (f) anexar(i.getAttribute('data-anexar'), f); });
    $('#cVisAba').onclick = () => visor && outraAba(visor.fonte, visor.pagina);
    $('#cVisFechar').onclick = () => { visor = null; $('#cVisor').hidden = true; $('#cFrame').src = 'about:blank'; };
    $('#fArt').onsubmit = e => {
      e.preventDefault();
      const c = { documento: $('#cDoc').value, artigo: $('#cArt').value.trim(), paragrafo: $('#cPar').value.trim(), inciso: $('#cInc').value.trim() };
      if (c.paragrafo && !/[úu]nico|§/i.test(c.paragrafo)) c.paragrafo = '§ ' + c.paragrafo.replace(/\D/g, '') + 'º';
      if (/[úu]nico/i.test(c.paragrafo)) c.paragrafo = 'parágrafo único';
      const onde = BL.ondeEncontrar(c);
      $('#cRes').innerHTML = onde.length ? `<b>${esc(BL.referencia(c))}</b>: ${onde.map(o => `<button class="btn sm" data-ab="${o.fonte}" data-p="${o.pagina}">${esc(o.rotulo)}</button>`).join(' ')}`
        : `<span class="muted">Não encontrei o art. ${esc(c.artigo)} no índice de ${esc(c.documento)}. Abra o Manual e procure pelo sumário.</span>`;
      $$('[data-ab]', $('#cRes')).forEach(b => b.onclick = () => abrir(b.getAttribute('data-ab'), Number(b.getAttribute('data-p')), BL.referencia(c)));
      if (onde.length) abrir(onde[0].fonte, onde[0].pagina, BL.referencia(c));
    };
    if (visor) abrir(visor.fonte, visor.pagina, visor.rotulo);
  }
  window.IPB_CONSULTA = { render, docId };
})();
