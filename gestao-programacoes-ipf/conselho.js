/* =============================================================================
   ÁREA DO CONSELHO · atas das reuniões e revisão
   - Só o Conselho e o gestor (pastor) veem. Secretário do Conselho e gestor editam.
   - Conferência automática (grátis, no próprio navegador) dos itens do Regulamento
     para Confecção de Atas que dá para checar no texto.
   - Revisão completa no Claude (claude.ai, com a conta do pastor): o sistema copia
     as instruções + a ata, e a resposta é colada de volta e guardada na ata.
   - Banco: função ipf_conselho (supabase/conselho.sql).
   Usa as funções do index.html expostas em window.IPF.
   ============================================================================= */
(function () {
  'use strict';
  const B = () => window.IPF;
  const $ = (id) => document.getElementById(id);
  const esc = (s) => B().escapeHtml(s == null ? '' : String(s));

  // ---------------------------------------------------------------------------
  // Regras (Manual Presbiteriano 2025: Regulamento para Confecção de Atas dos
  // Concílios da IPB, p. 549 a 560, e CI/IPB). "pag" = página do Manual.
  // ---------------------------------------------------------------------------
  const RULES = [
    { id: 'c01', grupo: 'Conteúdo da ata', ref: 'Regulamento de Atas, art. 10, § 1º', pag: '555', aplica: 'todas', texto: 'Número da ata, hora, data e local da reunião (em reunião on-line ou mista, o endereço da sede e o link da plataforma).' },
    { id: 'c02', grupo: 'Conteúdo da ata', ref: 'Regulamento de Atas, art. 10, § 2º', pag: '555', aplica: 'todas', texto: 'Membros presentes e ausentes; quem presidiu e quem fez a oração inicial.' },
    { id: 'c03', grupo: 'Conteúdo da ata', ref: 'Regulamento de Atas, art. 10, § 3º', pag: '555', aplica: 'todas', texto: 'Nomes completos na primeira vez em que aparecem.' },
    { id: 'c04', grupo: 'Conteúdo da ata', ref: 'Regulamento de Atas, art. 10, § 4º', pag: '555', aplica: 'todas', texto: 'Valores em dinheiro relevantes também por extenso.' },
    { id: 'c05', grupo: 'Conteúdo da ata', ref: 'Regulamento de Atas, art. 10, § 6º', pag: '556', aplica: 'todas', texto: 'Leitura e aprovação da ata anterior (ou o adiamento, com o motivo).' },
    { id: 'c06', grupo: 'Conteúdo da ata', ref: 'Regulamento de Atas, art. 10, § 7º', pag: '556', aplica: 'todas', texto: 'Registra as resoluções tomadas, sem relatar sugestões ou propostas não aprovadas.' },
    { id: 'c07', grupo: 'Conteúdo da ata', ref: 'Regulamento de Atas, art. 10, § 8º', pag: '556', aplica: 'todas', texto: 'Encerramento com a hora e o nome de quem fez a oração final.' },
    { id: 'c08', grupo: 'Conteúdo da ata', ref: 'Regulamento de Atas, art. 10, § 9º', pag: '556', aplica: 'todas', texto: 'No final, o nome do secretário que redigiu, quem transcreveu e as assinaturas.' },
    { id: 'c09', grupo: 'Conteúdo da ata', ref: 'Regulamento de Atas, art. 16', pag: '558', aplica: 'todas', texto: 'Se o presidente secretariou, assina como “Presidente-Secretário” (ou “Presidente e Secretário ad-hoc”).' },
    { id: 'c10', grupo: 'Conteúdo da ata', ref: 'Regulamento de Atas, art. 18, parágrafo único', pag: '558', aplica: 'todas', texto: 'Texto dividido em itens (sugestão: ASSUNTOS INTERNOS e ASSUNTOS EXTERNOS).' },
    { id: 'c11', grupo: 'Conteúdo da ata', ref: 'CI/IPB, art. 76', pag: '107', aplica: 'todas', texto: 'Quórum: o pastor e um terço dos presbíteros, nunca menos de dois.' },
    { id: 'k01', grupo: 'Atos do Conselho', ref: 'Regulamento de Atas, art. 12, § 1º', pag: '557', aplica: 'todas', texto: 'Profissão de fé: nome do candidato, exame (fé, conhecimento do Evangelho e prática da vida cristã) e se foi aceito.' },
    { id: 'k02', grupo: 'Atos do Conselho', ref: 'Regulamento de Atas, art. 12, § 2º, I', pag: '557', aplica: 'todas', texto: 'Relatório dos atos pastorais com as celebrações da Santa Ceia (datas, locais e celebrantes).' },
    { id: 'k03', grupo: 'Atos do Conselho', ref: 'Regulamento de Atas, art. 12, § 2º, II', pag: '557', aplica: 'todas', texto: 'Admissão de comungantes com os dados exigidos (nascimento, sexo, procedência, estado civil, profissão, endereço, modo de recepção e celebrante).' },
    { id: 'k04', grupo: 'Atos do Conselho', ref: 'Regulamento de Atas, art. 12, § 2º, III', pag: '557', aplica: 'todas', texto: 'Batismo e arrolamento de não comungantes (nome, nascimento, sexo, pais, celebrante, data e local).' },
    { id: 'k05', grupo: 'Atos do Conselho', ref: 'Regulamento de Atas, art. 12, § 2º, IV', pag: '557', aplica: 'todas', texto: 'Falecimentos, casamentos (com o número do registro) e transferências e outras mudanças no rol.' },
    { id: 'k06', grupo: 'Atos do Conselho', ref: 'Regulamento de Atas, art. 12, § 3º', pag: '558', aplica: 'todas', texto: 'Transcrição da ata da Assembleia que elegeu oficiais ou pastor, quando houve eleição.' },
    { id: 'k07', grupo: 'Atos do Conselho', ref: 'Regulamento de Atas, art. 12, § 4º', pag: '558', aplica: 'todas', texto: 'Assuntos disciplinares não ficam nesta ata: vão para ata e livro próprios.' },
    { id: 'k08', grupo: 'Atos do Conselho', ref: 'Regulamento de Atas, art. 17', pag: '558', aplica: 'todas', texto: 'Na última ata antes da reunião ordinária do Presbitério, a estatística do movimento espiritual e financeiro do ano.' },
    { id: 'f01', grupo: 'Forma', ref: 'Regulamento de Atas, art. 13', pag: '558', aplica: 'todas', texto: 'Sem entrelinhas, emendas ou rasuras.' },
    { id: 'f02', grupo: 'Forma', ref: 'Regulamento de Atas, art. 15', pag: '558', aplica: 'todas', texto: 'Correções só por AUTO DE CORREÇÃO, EMENDA ou ACRÉSCIMO lavrado em seguida.' },
    { id: 'f03', grupo: 'Forma', ref: 'Regulamento de Atas, art. 14; art. 10, § 5º', pag: '558', aplica: 'todas', texto: 'Só abreviações de títulos, tratamentos e as consagradas pelo uso (Rev., Presb., Diác., CI/IPB etc.).' },
    { id: 'f04', grupo: 'Forma', ref: 'Regulamento de Atas, art. 20', pag: '559', aplica: 'todas', texto: 'Páginas numeradas em sequência, no canto superior ou inferior direito, em negrito.' },
    { id: 'f05', grupo: 'Forma', ref: 'Regulamento de Atas, art. 2º, § 2º e § 3º', pag: '549', aplica: 'todas', texto: 'Folhas rubricadas pelo presidente e pelo secretário que exerceram as funções.' },
    { id: 'm01', grupo: 'Livro manuscrito', ref: 'Regulamento de Atas, art. 5º', pag: '551', aplica: 'manuscrito', texto: 'Margens de 3 cm com os assuntos na margem externa; tinta preta ou azul; texto justificado em uma coluna; ata começa na primeira linha e as linhas que sobram são inutilizadas.' },
    { id: 'd01', grupo: 'Livro digital', ref: 'Regulamento de Atas, art. 6º, § 1º a § 7º', pag: '551', aplica: 'digital', texto: 'Folha Carta, A4 ou Ofício, margens de 3 cm, retrato, impressa de um lado; fonte legível de 12 a 14 pontos; destaques só em títulos, ênfases e citações.' },
    { id: 'd02', grupo: 'Livro digital', ref: 'Regulamento de Atas, art. 6º, § 8º', pag: '553', aplica: 'digital', texto: 'Parágrafo único, sem recuo, em uma coluna, começando na primeira linha da página; linhas que sobram preenchidas com hífens.' },
    { id: 'd03', grupo: 'Livro digital', ref: 'Regulamento de Atas, art. 6º, § 9º; art. 7º', pag: '553', aplica: 'digital', texto: 'Notas de rodapé numeradas com: nº da ata, data e hora de início; presentes e ausentes; leitura e aprovação da ata; assuntos; data e hora do término.' }
  ];
  const rulesFor = (ata) => RULES.filter(r => r.aplica === 'todas' || r.aplica === (ata.format || 'digital'));
  const SIT = {
    conforme: { label: 'Conforme', cls: 'ok' }, nao_conforme: { label: 'Ajustar', cls: 'bad' },
    nao_verificavel: { label: 'Conferir', cls: 'check' }, nao_se_aplica: { label: 'Não se aplica', cls: 'na' }
  };
  const GRAV = {
    obrigatorio: { label: 'Obrigatório', cls: 'bad' }, recomendado: { label: 'Recomendado', cls: 'check' }, sugestao: { label: 'Sugestão', cls: 'na' }
  };
  const VERDICT = {
    sem_ajustes: { label: 'Sem ajustes', cls: 'ok' }, ajustes_leves: { label: 'Ajustes leves', cls: 'check' }, ajustes_necessarios: { label: 'Ajustes necessários', cls: 'bad' }
  };
  const KIND = { ordinaria: 'Ordinária', extraordinaria: 'Extraordinária' };
  const MONTHS = ['janeiro', 'fevereiro', 'marco', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];

  // ---------------------------------------------------------------------------
  // Conferência automática do texto (sem IA, sem custo)
  // ---------------------------------------------------------------------------
  const HORA = /\b\d{1,2}\s*(h|hs|hrs?|horas?)\s*(\d{2}\s*(min)?)?\b|\b\d{1,2}:\d{2}\b|\bhoras\b/;
  function autoCheck(ata) {
    const raw = String(ata.body || '');
    const n = B().normalize(raw).replace(/\s+/g, ' ');
    const L = n.length;
    const head = n.slice(0, Math.max(400, Math.round(L * 0.4)));
    const tail = n.slice(Math.max(0, L - Math.max(500, Math.round(L * 0.35))));
    const has = (re, s = n) => re.test(s);
    const out = {};
    const set = (id, sit, obs) => { out[id] = { sit, obs }; };
    if (L < 80) return null;

    // c01 número, data, hora e local
    {
      const falta = [];
      if (!ata.number && !has(/\bata\s*(n[o°º.]*\s*)?\d+/)) falta.push('número da ata');
      if (!has(new RegExp('\\b\\d{1,2}\\s*/\\s*\\d{1,2}\\s*/\\s*\\d{2,4}|\\bde\\s+(' + MONTHS.join('|') + ')\\b'))) falta.push('data');
      if (!has(HORA, head)) falta.push('hora de início');
      if (!has(/templo|sede|salao|\bsala\b|igreja|\brua\b|avenida|\bav\.|travessa|gabinete|residencia|on-?line|virtual|plataforma|meet|zoom|videoconfer/, head)) falta.push('local');
      const online = has(/on-?line|virtual|plataforma|google meet|\bmeet\b|zoom|videoconfer|teams/);
      if (online && !has(/https?:\/\/|meet\.google|zoom\.us|teams\.microsoft/)) falta.push('link da plataforma (reunião on-line ou mista)');
      set('c01', falta.length ? 'nao_conforme' : 'conforme', falta.length ? 'Não encontrei: ' + falta.join(', ') + '.' : 'Número, data, hora e local aparecem no texto.');
    }
    // c02 presentes, ausentes, presidente e oração inicial
    {
      const falta = [];
      if (!has(/presen(tes|ca|te)|compareceram|estiveram/)) falta.push('membros presentes');
      if (!has(/ausen(te|tes|cia)|justificad|nao compareceu|faltou|faltaram|todos os membros|totalidade/)) falta.push('ausentes (ou o registro de que não houve ausências)');
      if (!has(/presid/)) falta.push('quem presidiu');
      if (!has(/orac(ao|oes)|orou|invocac|deprecac|suplica/, head)) falta.push('quem fez a oração inicial');
      set('c02', falta.length ? 'nao_conforme' : 'conforme', falta.length ? 'Não encontrei: ' + falta.join(', ') + '.' : 'Presentes, ausentes, presidência e oração inicial registrados.');
    }
    set('c03', 'nao_verificavel', 'Confira se cada pessoa aparece com o nome completo na primeira citação.');
    // c04 valores por extenso
    {
      const vals = raw.match(/R\$\s*[\d.]+(,\d{2})?/g) || [];
      if (!vals.length) set('c04', 'nao_se_aplica', 'Não há valores em dinheiro no texto.');
      else {
        const sem = [];
        let idx = 0;
        vals.forEach(v => {
          const pos = raw.indexOf(v, idx); idx = pos + v.length;
          let after = raw.slice(idx, idx + 120);
          const nx = after.indexOf('R$'); if (nx >= 0) after = after.slice(0, nx);
          if (!/^\s*[(,–-]?\s*[^.;]{0,100}?(reais|real\b|centavos)/.test(B().normalize(after))) sem.push(v.replace(/\s+/g, ' '));
        });
        set('c04', sem.length ? 'nao_conforme' : 'conforme', sem.length ? 'Sem o valor por extenso: ' + [...new Set(sem)].slice(0, 6).join('; ') + '.' : 'Os valores vêm também por extenso.');
      }
    }
    // c05 ata anterior
    set('c05', has(/ata anterior|leitura (e aprovacao )?da ata|(lida|aprovada|lidas|aprovadas)[^.]{0,30}\bata|\bata[^.]{0,60}(lida|aprovada)|adiad[ao][^.]{0,40}\bata/)
      ? 'conforme' : 'nao_conforme',
      has(/ata anterior|leitura (e aprovacao )?da ata|(lida|aprovada)[^.]{0,30}\bata|\bata[^.]{0,60}(lida|aprovada)/) ? 'Leitura e aprovação da ata anterior registradas.' : 'Não encontrei o registro da leitura e aprovação (ou do adiamento) da ata anterior.');
    // c06 resoluções
    set('c06', has(/resolve|resolveu|aprova|aprovou|delibera|decidi|decidiu|determin|nomea|nomeou|homolog/) ? 'conforme' : 'nao_verificavel',
      has(/sugest|propos[ta]/) ? 'Há resoluções registradas. Confira se sugestões ou propostas não aprovadas foram relatadas sem necessidade.' : 'Confira se as resoluções estão registradas de forma clara.');
    // c07 encerramento
    {
      const falta = [];
      if (!has(/encerr|nada mais havendo|nada mais a tratar/, tail)) falta.push('declaração de encerramento');
      if (!has(HORA, tail)) falta.push('hora do encerramento');
      if (!has(/orac(ao|oes)|orou|bencao|impetrou|invocac|suplica/, tail)) falta.push('quem fez a oração final');
      set('c07', falta.length ? 'nao_conforme' : 'conforme', falta.length ? 'Não encontrei: ' + falta.join(', ') + '.' : 'Encerramento com hora e oração final.');
    }
    // c08 secretário e assinaturas
    set('c08', has(/secretari/, tail) ? 'conforme' : 'nao_conforme',
      has(/secretari/, tail) ? 'O secretário aparece no fechamento. Confira as assinaturas no livro.' : 'O fechamento não traz o nome do secretário que redigiu e lavrou a ata.');
    // c09 presidente-secretário
    if (has(/presidente[\s-]*(e\s*)?secretari|secretari[oa] ad[\s-]?hoc/)) set('c09', 'conforme', 'O texto registra o presidente acumulando a secretaria.');
    else set('c09', 'nao_se_aplica', 'Só se aplica quando o presidente secretaria a reunião.');
    // c10 itens
    set('c10', /(assuntos internos|assuntos externos)/.test(n) || /(^|\n)\s*(\d{1,2}|[ivx]{1,4})\s*[).:–-]\s+\S/i.test(raw) || /\bitem\s+\d/.test(n) ? 'conforme' : 'nao_conforme',
      /(assuntos internos|assuntos externos)/.test(n) ? 'Dividida em assuntos internos e externos.' : 'Sugestão: dividir o texto em itens (ASSUNTOS INTERNOS e ASSUNTOS EXTERNOS) para facilitar a pesquisa.');
    set('c11', has(/quorum/) ? 'conforme' : 'nao_verificavel', has(/quorum/) ? 'O texto menciona o quórum.' : 'Confira se havia o pastor e um terço dos presbíteros (mínimo de dois).');
    // atos do Conselho
    if (has(/profiss(ao|oes) de fe/)) {
      const ok = has(/exam/) && has(/aceit|aprov|receb|admit/);
      set('k01', ok ? 'conforme' : 'nao_conforme', ok ? 'Profissão de fé com exame e aceitação registrados.' : 'Há profissão de fé: registre o nome, o exame (fé, conhecimento do Evangelho e prática da vida cristã) e se foi aceito.');
    } else set('k01', 'nao_se_aplica', 'Não houve profissão de fé no texto.');
    set('k02', has(/santa ceia|ceia do senhor|\bceia\b/) ? 'conforme' : 'nao_verificavel',
      has(/santa ceia|ceia do senhor|\bceia\b/) ? 'Há registro da Santa Ceia. Confira datas, locais e celebrantes.' : 'Se houve Santa Ceia ou outros atos pastorais no período, registre-os.');
    set('k03', has(/admiss|admitid|recebid[oa]s?\s+(por|como|mediante)|jurisdic|carta de transfer/) ? 'nao_verificavel' : 'nao_se_aplica',
      has(/admiss|admitid|recebid[oa]s?\s+(por|como|mediante)|jurisdic|carta de transfer/) ? 'Há admissão de membros: confira se constam nascimento, sexo, procedência, estado civil, profissão, endereço, modo de recepção e celebrante.' : 'Não houve admissão de comungantes no texto.');
    if (has(/batism|batiz/)) {
      const ok = has(/nascid|nascimento/) && has(/\bpais\b|filh[oa] de|\bpai\b|\bmae\b/);
      set('k04', ok ? 'conforme' : 'nao_conforme', ok ? 'Batismo com nascimento e filiação.' : 'Há batismo: registre nome, nascimento, sexo, pais, celebrante, data e local.');
    } else set('k04', 'nao_se_aplica', 'Não houve batismo no texto.');
    set('k05', has(/falec|obito|casament|transfer|exclus|demiss/) ? 'nao_verificavel' : 'nao_se_aplica',
      has(/falec|obito|casament|transfer|exclus|demiss/) ? 'Há mudanças no rol: confira se os dados exigidos estão completos (no casamento, o número do registro).' : 'Não há mudanças no rol no texto.');
    if (has(/eleic|eleit[oa]s?\b|elegeu/)) set('k06', has(/transcri|transcrev/) ? 'conforme' : 'nao_conforme', has(/transcri|transcrev/) ? 'A ata da Assembleia foi transcrita.' : 'Há eleição: transcreva a ata da Assembleia que elegeu.');
    else set('k06', 'nao_se_aplica', 'Não houve eleição no texto.');
    set('k07', has(/disciplin|afastad[oa]s? da comunh|excomunh|deposic|suspens[ao]|admoesta|processo eclesi/) ? 'nao_conforme' : 'conforme',
      has(/disciplin|afastad[oa]s? da comunh|excomunh|deposic|suspens[ao]|admoesta|processo eclesi/) ? 'Parece haver assunto disciplinar: ele deve ficar em ata e livro próprios, não nesta ata.' : 'Nenhum assunto disciplinar no texto.');
    set('k08', 'nao_verificavel', 'Na última ata antes da reunião ordinária do Presbitério, registre a estatística do ano.');
    set('f01', 'nao_verificavel', 'Confira no livro: sem entrelinhas, emendas ou rasuras.');
    {
      const digo = (raw.match(/[^.]{0,40}\bdigo\b[^.]{0,40}/gi) || []).slice(0, 3);
      set('f02', digo.length ? 'nao_conforme' : 'nao_verificavel', digo.length ? 'Correção com “digo” no texto (' + digo.map(s => '“…' + s.trim() + '…”').join('; ') + '). Use AUTO DE CORREÇÃO, EMENDA ou ACRÉSCIMO.' : 'Se houver erro, corrija só por auto de correção, emenda ou acréscimo.');
    }
    {
      const inf = [...new Set((raw.match(/\b(vc|vcs|tb|tbm|pq|qdo|qto|msg|obs:|info|aprox\.|ref\.|dept\.|depto)\b/gi) || []).map(s => s.toLowerCase()))];
      set('f03', inf.length ? 'nao_conforme' : 'conforme', inf.length ? 'Abreviações informais: ' + inf.join(', ') + '. Escreva por extenso.' : 'Nenhuma abreviação informal encontrada.');
    }
    set('f04', 'nao_verificavel', 'Confira no livro a numeração das páginas.');
    set('f05', 'nao_verificavel', 'Confira no livro as rubricas do presidente e do secretário.');
    set('m01', 'nao_verificavel', 'Confira no livro: margens, tinta, alinhamento e linhas inutilizadas.');
    set('d01', 'nao_verificavel', 'Confira no arquivo impresso: papel, margens, fonte e destaques.');
    set('d02', 'nao_verificavel', 'Confira no arquivo impresso: parágrafo único, sem recuo, linhas finais com hífens.');
    set('d03', 'nao_verificavel', 'Confira as notas de rodapé numeradas (nº da ata, horários, presentes, ata anterior, assuntos).');
    return rulesFor(ata).map(r => ({ ...r, ...(out[r.id] || { sit: 'nao_verificavel', obs: '' }) }));
  }

  // ---------------------------------------------------------------------------
  // Estado
  // ---------------------------------------------------------------------------
  const S = { user: null, loaded: false, loading: false, atas: [], refs: [], docs: [], docDir: 'recebido', docStatus: '', docQ: '', docPending: [], iaBusy: false, level: 0, aiAuto: false, tab: 'atas', openId: null, ata: null, year: '', q: '', pending: [] };
  const CLAUDE_LINK_KEY = 'ipf_conselho_claude_link';
  const edit = () => S.level >= 2;

  async function api(action, payload) {
    const IPF = B();
    let res;
    try {
      const headers = { 'Content-Type': 'application/json', apikey: IPF.supabaseKey };
      if (/^eyJ/.test(IPF.supabaseKey)) headers.Authorization = 'Bearer ' + IPF.supabaseKey;
      res = await fetch(IPF.supabaseUrl + '/rest/v1/rpc/ipf_conselho', {
        method: 'POST', headers, body: JSON.stringify({ req: { action, token: IPF.token(), payload } })
      });
    } catch (e) {
      throw Object.assign(new Error('Sem conexão com o banco de dados. Verifique a internet.'), { code: 'NETWORK' });
    }
    let j = null;
    try { j = await res.json(); } catch (e) { j = null; }
    if (res.status === 404) throw Object.assign(new Error('A área do Conselho ainda não foi instalada no banco de dados (supabase/conselho.sql).'), { code: 'ERROR' });
    if (!res.ok || !j || typeof j.ok !== 'boolean') throw Object.assign(new Error('Resposta inválida do banco de dados (' + res.status + ').'), { code: 'BAD_RESPONSE' });
    if (!j.ok) throw Object.assign(new Error(j.error || 'Erro no banco de dados.'), { code: j.code });
    if (j.conselho) Object.assign(S, { atas: j.conselho.atas || [], refs: j.conselho.refs || [], docs: j.conselho.docs || [], level: j.conselho.level || 0, aiAuto: !!j.conselho.aiAuto, loaded: true });
    if (j.ata && S.openId === j.ata.id) S.ata = j.ata;
    return j;
  }
  async function call(action, payload, okMsg) {
    try {
      const r = await api(action, payload);
      if (okMsg) B().showToast(okMsg);
      return r;
    } catch (e) { B().handleApiError(e); return null; }
  }
  async function load(force) {
    if (S.loading || (S.loaded && !force)) return;
    S.loading = true;
    try { await api('list'); } catch (e) { S.error = e.message; if (e.code === 'AUTH') B().handleApiError(e); }
    S.loading = false;
    render();
  }
  async function openAta(id) {
    S.openId = id; S.ata = null; S.tab = 'atas';
    render();
    window.scrollTo(0, 0);
    const r = await call('getAta', { id });
    if (r && r.ata) { S.ata = r.ata; render(); }
    else { S.openId = null; render(); }
  }

  // ---------------------------------------------------------------------------
  // Tela
  // ---------------------------------------------------------------------------
  const chip = (cls, label) => `<span class="cs-chip ${cls}">${esc(label)}</span>`;
  const kb = (n) => n > 1024 * 1024 ? (n / 1024 / 1024).toFixed(1).replace('.', ',') + ' MB' : Math.max(1, Math.round(n / 1024)) + ' KB';
  const ataTitle = (a) => 'Ata' + (a.number ? ' nº ' + a.number : '') + ' · ' + B().formatDatePt(a.date);
  function reviewChip(a) {
    if (a.reviewState === 'analisando') return chip('check', 'Revisão em andamento');
    if (a.reviewState === 'erro') return chip('bad', 'Revisão com erro');
    if (a.reviewState === 'pronta') {
      const v = VERDICT[a.reviewVerdict] || { label: 'Revisada', cls: 'na' };
      const pend = Math.max(0, (a.reviewCount || 0) - (a.reviewDone || []).length);
      return chip(v.cls, v.label + (a.reviewCount ? ` · ${pend ? pend + ' pendente' + (pend > 1 ? 's' : '') : 'todos feitos'}` : ''));
    }
    return chip('na', 'Sem análise da IA');
  }

  function render() {
    const IPF = B();
    const root = $('cons-root');
    if (!root || !IPF) return;
    const me = IPF.user();
    if (!me) return;
    if (S.user !== me.id) { Object.assign(S, { user: me.id, loaded: false, atas: [], refs: [], openId: null, ata: null, error: null }); }
    $('cons-edit-actions').hidden = !(edit() && !S.openId && S.tab === 'atas');
    $('cons-intro').textContent = !S.loaded ? 'Área restrita ao Conselho.' : (edit()
      ? 'Área restrita ao Conselho: atas das reuniões, conferência pelo Regulamento de Atas da IPB, análise por IA e documentos recebidos.'
      : 'Área restrita ao Conselho. Você consulta as atas e as revisões; o Secretário do Conselho e o pastor anexam e alteram.');
    if (!IPF.remote) { root.innerHTML = '<p class="modal-text">A área do Conselho precisa do banco de dados conectado.</p>'; return; }
    if (!S.loaded) {
      root.innerHTML = S.error ? `<div class="card cs-card"><p class="modal-text">${esc(S.error)}</p><button class="btn btn-secondary" data-cs="reload">Tentar de novo</button></div>`
        : '<div class="card cs-card"><p class="modal-text">Carregando as atas…</p></div>';
      if (!S.error) load();
      return;
    }
    if (S.openId) { root.innerHTML = renderDetail(); bindDetail(); return; }
    const tabs = [['atas', 'Atas'], ['docs', 'Documentos'], ['refs', 'Manuais e regulamentos'], ['claude', 'Revisar no claude.ai']];
    root.innerHTML = `<div class="fin-tabs" role="tablist">${tabs.map(([k, l]) => `<button class="fin-tab ${S.tab === k ? 'active' : ''}" data-cs="tab" data-id="${k}" role="tab" aria-selected="${S.tab === k}">${l}</button>`).join('')}</div>`
      + (S.tab === 'atas' ? renderList() : S.tab === 'docs' ? renderDocs() : S.tab === 'refs' ? renderRefs() : renderHowTo());
    if (S.tab === 'atas') {
      const y = $('cs-year'), q = $('cs-search');
      if (y) y.addEventListener('change', () => { S.year = y.value; render(); });
      if (q) q.addEventListener('input', () => { S.q = q.value; const pos = q.selectionStart; render(); const nq = $('cs-search'); nq.focus(); nq.setSelectionRange(pos, pos); });
    }
    if (S.tab === 'docs') {
      const st = $('cs-doc-status'), q = $('cs-doc-search');
      if (st) st.addEventListener('change', () => { S.docStatus = st.value; render(); });
      if (q) q.addEventListener('input', () => { S.docQ = q.value; const pos = q.selectionStart; render(); const nq = $('cs-doc-search'); nq.focus(); nq.setSelectionRange(pos, pos); });
    }
    if (S.tab === 'claude') {
      const inp = $('cs-claude-link');
      if (inp) inp.addEventListener('change', () => {
        const v = inp.value.trim();
        if (v && !/^https:\/\/claude\.ai\//.test(v)) { IPF.showToast('Cole um link que comece com https://claude.ai/', 'error'); return; }
        localStorage.setItem(CLAUDE_LINK_KEY, v);
        IPF.showToast(v ? 'Link do projeto salvo neste aparelho.' : 'Link removido.');
      });
    }
  }

  function renderList() {
    const years = [...new Set(S.atas.map(a => (a.date || '').slice(0, 4)).filter(Boolean))].sort().reverse();
    const q = B().normalize(S.q);
    const rows = S.atas.filter(a => (!S.year || (a.date || '').startsWith(S.year)) &&
      (!q || B().normalize([a.number, a.president, a.secretary, a.notes, B().formatDatePt(a.date)].join(' ')).includes(q)));
    const pend = S.atas.filter(a => a.reviewState === 'pronta' && (a.reviewCount || 0) > (a.reviewDone || []).length).length;
    const kpi = (v, l) => `<div class="card stat-card"><div><div class="stat-val" style="font-size:1.25rem">${v}</div><div class="stat-lbl">${l}</div></div></div>`;
    return `<div class="kpi-grid">${kpi(S.atas.length, 'Atas guardadas')}${kpi(S.atas.filter(a => a.status === 'aprovada').length, 'Aprovadas pelo Conselho')}${kpi(S.atas.filter(a => a.reviewState === 'pronta').length, 'Analisadas pela IA')}${kpi(pend, 'Com ajustes pendentes')}</div>
      <div class="card filter-panel"><div class="filter-row split">
        <div class="search-box">
          <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><circle cx="11" cy="11" r="8"/><line x1="21" y1="21" x2="16.65" y2="16.65"/></svg>
          <label for="cs-search" class="sr-only">Buscar</label>
          <input type="search" id="cs-search" class="form-control" placeholder="Buscar por número, nome ou data…" value="${esc(S.q)}">
        </div>
        <div class="filter-item"><label for="cs-year">Ano</label>
          <select id="cs-year" class="form-control"><option value="">Todos</option>${years.map(y => `<option ${S.year === y ? 'selected' : ''}>${y}</option>`).join('')}</select></div>
      </div></div>
      ${rows.length ? `<div class="cs-list">${rows.map(a => `
        <button type="button" class="card cs-row" data-cs="open" data-id="${esc(a.id)}">
          <span class="cs-row-main"><span class="cell-strong">${esc(ataTitle(a))}</span>
            <span class="cell-sub">${esc(KIND[a.kind] || '')}${a.book ? ' · Livro ' + esc(a.book) : ''}${a.pages ? ' · fls. ' + esc(a.pages) : ''}${a.files.length ? ' · 📎 ' + a.files.length : ''}${a.hasBody ? ' · texto' : ''}</span></span>
          <span class="cs-row-tags">${a.status === 'aprovada' ? chip('ok', 'Aprovada') : chip('na', 'Rascunho')}${reviewChip(a)}</span>
          <span class="cs-row-go" aria-hidden="true">›</span>
        </button>`).join('')}</div>`
        : `<div class="card empty-state"><p class="cell-strong">${S.atas.length ? 'Nenhuma ata encontrada' : 'Nenhuma ata ainda'}</p><p>${S.atas.length ? 'Ajuste a busca ou o ano.' : (edit() ? 'Use “Nova ata” para anexar a primeira (PDF, Word ou texto).' : 'O Secretário do Conselho ainda não anexou atas.')}</p></div>`}`;
  }

  function renderRefs() {
    const adm = B().isAdmin();
    return `<div class="card cs-card">
      <p class="modal-text">Documentos de consulta do Conselho. Para a revisão no Claude, anexe estes arquivos uma vez no Projeto do Claude (veja a aba “Como revisar no Claude”).</p>
      <ul class="cs-files">${S.refs.map(r => `<li><span class="grow">📘 <span class="cell-strong">${esc(r.name)}</span> <span class="muted">· ${kb(r.size)}</span>${r.description ? `<span class="cell-sub">${esc(r.description)}</span>` : ''}</span>
        <button type="button" class="btn btn-secondary btn-sm" data-cs="file" data-id="${esc(r.id)}">Baixar</button>
        ${adm ? `<button type="button" class="btn-icon danger" data-cs="del-ref" data-id="${esc(r.id)}" aria-label="Excluir" title="Excluir">${B().icons.trash}</button>` : ''}</li>`).join('')
        || '<li><span class="grow muted">Nenhum documento ainda.</span></li>'}</ul>
      ${adm ? `<div class="cs-actions"><label class="btn btn-secondary">Adicionar documento (PDF, Word ou .txt)<input type="file" id="cs-ref-file" accept=".pdf,.docx,.txt,application/pdf,text/plain" hidden data-cs-change="ref-file"></label></div>` : ''}
    </div>`;
  }

  function projectInstructions() {
    return `Você ajuda o Secretário do Conselho da Igreja Presbiteriana Filadélfia (IPB) a revisar as atas das reuniões do Conselho.
Use como base os arquivos deste projeto: o Manual Presbiteriano 2025 (Constituição da IPB, Princípios de Liturgia) e o Regulamento para Confecção de Atas dos Concílios da IPB.
Em cada crítica, cite o documento, o artigo, o parágrafo, o inciso e a página do Manual Presbiteriano 2025 (a página aparece no cabeçalho de cada página do texto). Nunca invente artigo ou página; se não tiver certeza, deixe em branco.
Quando eu colar uma ata com o pedido de revisão do sistema, responda SOMENTE com o bloco JSON no formato pedido, sem texto antes ou depois.`;
  }

  function renderHowTo() {
    const link = localStorage.getItem(CLAUDE_LINK_KEY) || '';
    return `<div class="card cs-card cs-howto">
      <h3 class="panel-title">Revisão no Claude, sem custo extra</h3>
      <p class="modal-text">A revisão completa usa a sua conta do Claude (claude.ai), a mesma que você já usa. O sistema prepara o pedido com a ata e as regras; você cola no Claude e cola a resposta de volta aqui. Prepare uma vez:</p>
      <ol class="cs-steps">
        <li>No <a href="https://claude.ai/projects" target="_blank" rel="noopener">claude.ai</a>, abra <strong>Projetos</strong> e crie o projeto <strong>Atas do Conselho IPF</strong>.</li>
        <li>Em <strong>Arquivos</strong> do projeto, envie o Manual Presbiteriano e o Regulamento de Atas (baixe na aba “Manuais e regulamentos”).</li>
        <li>Em <strong>Instruções</strong> do projeto, cole este texto: <button type="button" class="btn btn-secondary btn-sm" data-cs="copy-instructions">Copiar instruções</button></li>
        <li>Copie o endereço do projeto (barra do navegador) e cole aqui, para o botão “Revisar no Claude” abrir direto nele:
          <input type="url" id="cs-claude-link" class="form-control" placeholder="https://claude.ai/project/…" value="${esc(link)}"></li>
      </ol>
      <p class="modal-text">Depois, em cada ata: <strong>Revisar no Claude</strong> → cole no projeto (e anexe o PDF, se a ata for digitalizada) → copie a resposta → <strong>Colar resposta do Claude</strong>.</p>
      <p class="form-hint">Sem o projeto também funciona, mas o Claude cita os artigos de memória e pode errar as páginas.</p>
    </div>`;
  }

  function renderDetail() {
    const a = S.ata;
    const back = `<button type="button" class="btn btn-secondary cs-back" data-cs="back" aria-label="Voltar para a lista de atas">
      <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" aria-hidden="true"><polyline points="15 18 9 12 15 6"/></svg> Voltar para as atas</button>`;
    if (!a) return back + '<div class="card cs-card"><p class="modal-text">Abrindo a ata…</p></div>';
    const meta = [
      ['Reunião', (KIND[a.kind] || '') + (a.time ? ' · ' + a.time : '')], ['Livro', a.book], ['Folhas', a.pages],
      ['Presidente', a.president], ['Secretário', a.secretary], ['Formato do livro', a.format === 'manuscrito' ? 'Manuscrito' : 'Digital']
    ].filter(([, v]) => v);
    const checks = autoCheck(a);
    return `${back}
      <div class="card cs-card">
        <div class="cs-head">
          <div><h3 class="panel-title">${esc(ataTitle(a))}</h3>
            <div class="cs-row-tags">${a.status === 'aprovada' ? chip('ok', 'Aprovada pelo Conselho') : chip('na', 'Rascunho')}${reviewChip(a)}</div></div>
          ${edit() ? `<div class="cs-actions"><button class="btn btn-secondary" data-cs="edit">Editar</button>
            <button class="btn-icon danger" data-cs="delete" aria-label="Excluir ata" title="Excluir ata">${B().icons.trash}</button></div>` : ''}
        </div>
        ${meta.length ? `<dl class="cs-meta">${meta.map(([k, v]) => `<div><dt>${esc(k)}</dt><dd>${esc(v)}</dd></div>`).join('')}</dl>` : ''}
        ${a.notes ? `<p class="modal-text">${esc(a.notes)}</p>` : ''}
        <h4 class="cs-sub">Arquivos</h4>
        <ul class="cs-files">${a.files.map(f => `<li><span class="grow">📎 ${esc(f.name)} <span class="muted">· ${kb(f.size)}</span></span>
            <button type="button" class="btn btn-secondary btn-sm" data-cs="file" data-id="${esc(f.id)}">Abrir</button>
            ${edit() ? `<button type="button" class="btn-icon danger" data-cs="del-file" data-id="${esc(f.id)}" aria-label="Excluir arquivo" title="Excluir arquivo">${B().icons.trash}</button>` : ''}</li>`).join('')
          || '<li><span class="grow muted">Nenhum arquivo anexado.</span></li>'}</ul>
        ${edit() ? `<label class="btn btn-secondary btn-sm cs-attach">+ Anexar arquivo<input type="file" multiple hidden accept=".pdf,.docx,.doc,.txt,image/*,application/pdf" data-cs-change="attach"></label>` : ''}
        ${a.body ? `<details class="cs-body"><summary>Texto da ata (${a.body.length.toLocaleString('pt-BR')} caracteres)</summary><div class="cs-body-text">${esc(a.body)}</div></details>` : ''}
      </div>

      <div class="card cs-card">
        <div class="cs-head"><div><h3 class="panel-title">Análise da IA</h3>
          <p class="form-hint">Análise completa da ata pelo Regulamento de Atas e pelo Manual Presbiteriano, feita aqui no sistema.</p></div>
          ${edit() ? `<div class="cs-actions">
            <button class="btn btn-primary" data-cs="ia" ${S.iaBusy ? 'disabled' : ''}>${S.iaBusy ? 'Analisando…' : (a.review ? 'Analisar de novo' : 'Analisar com IA')}</button>
            <details class="cs-more"><summary class="btn btn-secondary">Outras opções</summary><div class="cs-more-menu">
              <button class="btn btn-secondary btn-sm" data-cs="claude">Revisar no claude.ai</button>
              <button class="btn btn-secondary btn-sm" data-cs="paste">Colar resposta do Claude</button></div></details></div>` : ''}
        </div>
        ${S.iaBusy ? '<p class="modal-text cs-busy">A IA está lendo a ata e conferindo com o Regulamento. Leva de 30 segundos a 2 minutos.</p>' : ''}
        ${renderReview(a)}
      </div>

      <div class="card cs-card">
        <div class="cs-head"><div><h3 class="panel-title">Conferência automática</h3>
          <p class="form-hint">Feita na hora pelo sistema, sem IA, nos itens que dá para checar no texto. O que precisa de olho humano aparece como “Conferir”.</p></div></div>
        ${checks ? renderChecks(checks, true) : `<p class="modal-text">${a.files.length ? 'A ata está só no arquivo anexado. Para a conferência automática, ' + (edit() ? 'use “Editar” e cole o texto da ata (ou anexe em Word). Uma ata digitalizada (foto ou PDF escaneado) só pode ser revisada no Claude.' : 'o texto da ata precisa ser colado no sistema.') : 'Cole o texto da ata ou anexe o arquivo para conferir.'}</p>`}
      </div>`;
  }

  const hasFund = (f) => !!(f && (f.documento || f.artigo));
  // Fundamento do ajuste: o que a IA citou; se ela não citou, o artigo do item da lista (regraId) em que o ajuste se baseia.
  function fundOf(x, regras) {
    const f = x.fundamento || {}, rule = x.regraId && regras.get(x.regraId);
    if (hasFund(f) && !/^sem artigo/i.test(f.documento || '')) {
      const parts = [f.documento, f.artigo && (/^art/i.test(f.artigo) ? f.artigo : 'art. ' + f.artigo), f.paragrafo, f.inciso && (/^inc/i.test(f.inciso) ? f.inciso : 'inciso ' + f.inciso), f.alinea && 'alínea ' + f.alinea].filter(Boolean);
      return { ref: parts.join(', '), pag: f.pagina || (rule && rule.pag) || '', cit: f.citacao || (rule && rule.texto) || '' };
    }
    if (rule) return { ref: rule.ref, pag: rule.pag, cit: f.citacao || rule.texto };
    if (hasFund(f) || f.citacao) return { ref: 'Sem artigo específico', pag: '', cit: f.citacao || '' };
    return { ref: '', pag: '', cit: '' };
  }
  function fundHtml(fd) {
    if (!fd.ref && !fd.cit) return '<p class="cs-fund muted">📖 A IA não indicou a norma deste ajuste. Confira antes de corrigir.</p>';
    return `<p class="cs-fund">📖 <strong>${esc(fd.ref || 'Fundamento')}</strong>${fd.pag ? ` · Manual Presbiteriano 2025, p. ${esc(fd.pag)}` : ''}${fd.cit ? `<span class="cs-fund-cit">${esc(fd.cit)}</span>` : ''}</p>`;
  }

  function renderReview(a) {
    if (a.reviewState === 'analisando') return '<p class="modal-text">A revisão automática está em andamento. Volte em alguns minutos.</p>';
    if (a.reviewState === 'erro') return `<p class="modal-text cs-err">${esc(a.reviewError || 'A revisão não terminou.')}</p>`;
    const r = a.review;
    if (!r) return S.iaBusy ? '' : `<p class="modal-text">${edit() ? 'Ainda não analisada. Clique em “Analisar com IA”.' : 'Ainda não analisada pela IA.'}</p>`;
    const done = new Set(a.reviewDone || []);
    const v = VERDICT[r.parecer] || { label: 'Revisada', cls: 'na' };
    const ajustes = Array.isArray(r.ajustes) ? r.ajustes : [];
    const order = { obrigatorio: 0, recomendado: 1, sugestao: 2 };
    const sorted = ajustes.map((x, i) => ({ ...x, _i: i })).sort((x, y) => (order[x.gravidade] ?? 3) - (order[y.gravidade] ?? 3) || x._i - y._i);
    const pend = ajustes.filter(x => !done.has(x.id)).length;
    const regras = new Map((r.regras || RULES).map(g => [g.id, g]));
    const ver = Array.isArray(r.verificacoes) ? r.verificacoes : [];
    return `<div class="cs-verdict">${chip(v.cls, v.label)} <span class="form-hint">${esc(a.reviewModel || 'Claude')} · ${a.reviewAt ? new Date(a.reviewAt).toLocaleString('pt-BR') : ''}${a.reviewBy ? ' · gravada por ' + esc(a.reviewBy) : ''}</span></div>
      ${r.resumo ? `<div class="cs-summary">${esc(r.resumo).replace(/\n+/g, '<br><br>')}</div>` : ''}
      <h4 class="cs-sub">Ajustes ${ajustes.length ? `<span class="muted">(${ajustes.length}${pend !== ajustes.length ? ', ' + pend + ' pendente' + (pend === 1 ? '' : 's') : ''})</span>` : ''}</h4>
      ${sorted.length ? `<ol class="cs-adj">${sorted.map(x => {
        const g = GRAV[x.gravidade] || GRAV.sugestao, isDone = done.has(x.id), fd = fundOf(x, regras);
        return `<li class="${isDone ? 'done' : ''}">
          <div class="cs-adj-top">${chip(g.cls, g.label)}${x.onde ? `<span class="cs-where">${esc(x.onde)}</span>` : ''}</div>
          <p class="cs-prob">${esc(x.problema || '')}</p>
          ${x.ajuste ? `<div class="cs-fix"><span class="cs-fix-l">Ajuste</span> ${esc(x.ajuste)}</div>` : ''}
          ${fundHtml(fd)}
          ${edit() ? `<label class="cs-done"><input type="checkbox" data-cs-change="done" data-id="${esc(x.id)}" ${isDone ? 'checked' : ''}> Ajuste feito</label>` : (isDone ? '<span class="form-hint">✓ Ajuste feito</span>' : '')}
        </li>`;
      }).join('')}</ol>` : '<p class="modal-text">Nenhum ajuste apontado.</p>'}
      ${ver.length ? `<details class="cs-body"><summary>Itens conferidos pelo Claude (${ver.length})</summary>${renderChecks(ver.map(x => ({ ...(regras.get(x.regraId) || { texto: x.regraId, ref: '' }), sit: x.situacao, obs: x.observacao })))}</details>` : ''}`;
  }

  function renderChecks(list, split) {
    const cnt = (s) => list.filter(c => c.sit === s).length;
    const tally = `<p class="form-hint cs-tally">${chip('ok', cnt('conforme') + ' conforme')} ${chip('bad', cnt('nao_conforme') + ' ajustar')} ${chip('check', cnt('nao_verificavel') + ' conferir')} ${chip('na', cnt('nao_se_aplica') + ' não se aplica')}</p>`;
    if (split) {
      const bad = list.filter(c => c.sit === 'nao_conforme'), rest = list.filter(c => c.sit !== 'nao_conforme');
      return tally + (bad.length ? checkGroups(bad) : '<p class="modal-text">Nada a ajustar nos itens que o sistema consegue conferir.</p>')
        + `<details class="cs-body"><summary>Ver os outros ${rest.length} itens (conformes, a conferir no livro e que não se aplicam)</summary>${checkGroups(rest)}</details>`;
    }
    return tally + checkGroups(list);
  }
  function checkGroups(list) {
    const groups = [...new Set(list.map(c => c.grupo || 'Outros'))];
    return groups.map(gname => `<h4 class="cs-sub">${esc(gname)}</h4><ul class="cs-checks">${list.filter(c => (c.grupo || 'Outros') === gname).map(c => {
        const s = SIT[c.sit] || SIT.nao_verificavel;
        return `<li class="${s.cls}">${chip(s.cls, s.label)}<div><span class="cs-ck-t">${esc(c.texto)}</span>
          ${c.obs ? `<span class="cs-ck-o">${esc(c.obs)}</span>` : ''}
          ${c.ref ? `<span class="cs-ck-r">📖 ${esc(c.ref)}${c.pag ? ' · Manual Presbiteriano 2025, p. ' + esc(c.pag) : ''}</span>` : ''}</div></li>`;
      }).join('')}</ul>`).join('');
  }

  function bindDetail() { /* eventos delegados em onClick/onChange */ }

  // ---------------------------------------------------------------------------
  // Pedido para o Claude e leitura da resposta
  // ---------------------------------------------------------------------------
  function claudePrompt(a, api) {
    const dados = {
      numero: a.number, data: a.date, hora: a.time, tipo: KIND[a.kind], livro: a.book, folhas: a.pages,
      formato_do_livro: a.format, presidente: a.president, secretario: a.secretary, observacoes: a.notes
    };
    const anexos = a.files.filter(f => !/text\/plain|wordprocessingml/.test(f.mime));
    return `REVISÃO DE ATA DO CONSELHO — Igreja Presbiteriana Filadélfia (IPB)

Revise a ata abaixo como um secretário experiente, com base no Regulamento para Confecção de Atas dos Concílios da IPB e no Manual Presbiteriano 2025 (CI/IPB e PL/IPB)${'' /* os arquivos ficam no Projeto do Claude */}. Se estes documentos estiverem anexados no projeto, use-os e cite a página.

1. Aponte em "ajustes" cada correção necessária ou recomendada, na ordem em que aparecem na ata:
   - "gravidade": "obrigatorio" (descumpre o Regulamento ou a CI/IPB), "recomendado" (boa prática ou clareza) ou "sugestao" (estilo, ortografia, padronização);
   - "onde": localização na ata (parágrafo, item ou página) com um trecho curto entre aspas;
   - "problema": o que está errado ou faltando;
   - "ajuste": o que fazer, de preferência com a redação sugerida pronta para copiar;
   - "regraId": o id do item da lista de Verificações abaixo em que o ajuste se baseia (ex.: "d03"), quando houver;
   - "fundamento": OBRIGATÓRIO em todo ajuste. Diga em que norma o ajuste se baseia: documento ("Regulamento de Atas", "CI/IPB", "PL/IPB" ou "Princípios de Liturgia"), artigo, parágrafo, inciso, alínea e a página do Manual Presbiteriano 2025, e em "citacao" o que a norma determina, em uma frase. Use os artigos e páginas da lista de Verificações sempre que o ajuste tiver relação com um deles. Nunca invente artigo nem página. Se o ajuste não vier de um artigo (ortografia, clareza, padronização), escreva em "documento" "Sem artigo específico" e explique em "citacao" a base (ex.: "norma culta da língua portuguesa" ou "boa prática de redação de atas").
   - Todo item que você marcar "nao_conforme" em "verificacoes" precisa ter um ajuste com o mesmo regraId.
2. Em "verificacoes", responda cada item da lista abaixo pelo regraId com "conforme", "nao_conforme", "nao_verificavel" (o material não permite concluir) ou "nao_se_aplica", e uma observação curta. Não marque "conforme" sem evidência.
3. Em "resumo", de 1 a 3 parágrafos curtos com a avaliação geral. Em "parecer": "sem_ajustes", "ajustes_leves" ou "ajustes_necessarios".
4. Assunto disciplinar na ata é ajuste obrigatório (vai para livro próprio); não repita detalhes pessoais.

Verificações:
${rulesFor(a).map(r => `- ${r.id} [${r.ref}, p. ${r.pag}]: ${r.texto}`).join('\n')}

Dados da reunião: ${JSON.stringify(dados)}
${api ? (a.body ? '' : '\nO original da ata (PDF ou foto) está anexado nesta mensagem: leia-o com atenção, inclusive a forma (folhas, rubricas, assinaturas).\n')
  : (anexos.length ? `\nO original da ata está no arquivo ${anexos.map(f => '“' + f.name + '”').join(', ')}${a.body ? ' (anexe-o também, para a conferência da forma)' : ' — ANEXE O ARQUIVO nesta conversa antes de enviar'}.\n` : '')}
${a.body ? `TEXTO DA ATA:\n"""\n${a.body}\n"""\n` : ''}
RESPONDA SOMENTE com um bloco JSON neste formato (sem texto antes ou depois):
{"parecer":"ajustes_necessarios","resumo":"...","ajustes":[{"gravidade":"obrigatorio","onde":"...","problema":"...","ajuste":"...","regraId":"c02","fundamento":{"documento":"Regulamento de Atas","artigo":"10","paragrafo":"§ 2º","inciso":"","alinea":"","pagina":"555","citacao":"A ata deve registrar os membros presentes e ausentes, quem presidiu e quem orou no início."}}],"verificacoes":[{"regraId":"c01","situacao":"conforme","observacao":"..."}]}`;
  }

  function parseClaude(text) {
    let t = String(text || '').trim();
    const fence = t.match(/```(?:json)?\s*([\s\S]*?)```/i);
    if (fence) t = fence[1];
    const i = t.indexOf('{'), j = t.lastIndexOf('}');
    if (i < 0 || j <= i) throw new Error('Não encontrei a resposta no formato do sistema. Copie a resposta inteira do Claude (o bloco que começa com { ).');
    let r;
    try { r = JSON.parse(t.slice(i, j + 1)); } catch (e) { throw new Error('A resposta veio incompleta ou cortada. Peça ao Claude: “Repita só o JSON completo”.'); }
    if (!r || !Array.isArray(r.ajustes)) throw new Error('A resposta não tem a lista de ajustes. Peça ao Claude para responder no formato pedido.');
    const str = (v, n) => String(v == null ? '' : v).slice(0, n);
    const out = {
      parecer: VERDICT[r.parecer] ? r.parecer : (r.ajustes.some(x => x.gravidade === 'obrigatorio') ? 'ajustes_necessarios' : r.ajustes.length ? 'ajustes_leves' : 'sem_ajustes'),
      resumo: str(r.resumo, 6000),
      ajustes: r.ajustes.slice(0, 200).map((x, k) => ({
        id: 'a' + (k + 1), gravidade: GRAV[x.gravidade] ? x.gravidade : 'recomendado',
        onde: str(x.onde, 800), problema: str(x.problema, 2000), ajuste: str(x.ajuste, 4000),
        regraId: str(x.regraId, 10),
        fundamento: x.fundamento && typeof x.fundamento === 'object' ? Object.fromEntries(['documento', 'artigo', 'paragrafo', 'inciso', 'alinea', 'pagina', 'citacao'].map(k2 => [k2, str(x.fundamento[k2], k2 === 'citacao' ? 600 : 120)])) : {}
      })),
      verificacoes: (Array.isArray(r.verificacoes) ? r.verificacoes : []).slice(0, 60).map(x => ({
        regraId: str(x.regraId, 10), situacao: SIT[x.situacao] ? x.situacao : 'nao_verificavel', observacao: str(x.observacao, 1000)
      })),
      regras: RULES.map(({ id, grupo, ref, pag, texto }) => ({ id, grupo, ref, pag, texto }))
    };
    // ajuste sem regraId: usa o item "não conforme" que fala do mesmo assunto, se só houver um
    const bad = out.verificacoes.filter(v => v.situacao === 'nao_conforme').map(v => v.regraId);
    const usados = new Set(out.ajustes.map(x => x.regraId).filter(Boolean));
    const sobra = bad.filter(id => !usados.has(id));
    out.ajustes.forEach(x => {
      if (!x.regraId && !hasFund(x.fundamento) && sobra.length === 1 && out.ajustes.filter(y => !y.regraId && !hasFund(y.fundamento)).length === 1) x.regraId = sobra[0];
    });
    return out;
  }

  async function copyText(text) {
    try { await navigator.clipboard.writeText(text); return true; } catch (e) { /* segue para o modo antigo */ }
    const ta = document.createElement('textarea');
    ta.value = text; ta.style.position = 'fixed'; ta.style.opacity = '0';
    document.body.appendChild(ta); ta.select();
    let ok = false;
    try { ok = document.execCommand('copy'); } catch (e) { ok = false; }
    ta.remove();
    return ok;
  }

  // ---------------------------------------------------------------------------
  // Arquivos: Word (.docx) e PDF viram texto no próprio navegador
  // ---------------------------------------------------------------------------
  function blobToBase64(blob) {
    return new Promise((res, rej) => { const r = new FileReader(); r.onload = () => res(String(r.result).split(',')[1] || ''); r.onerror = rej; r.readAsDataURL(blob); });
  }
  // leitor de .zip (Word .docx e o .zip que o Google Drive gera ao baixar uma pasta)
  function listZip(buf) {
    const dv = new DataView(buf);
    let eocd = -1;
    for (let i = buf.byteLength - 22; i >= Math.max(0, buf.byteLength - 66000); i--) if (dv.getUint32(i, true) === 0x06054b50) { eocd = i; break; }
    if (eocd < 0) throw new Error('Arquivo compactado inválido.');
    const count = dv.getUint16(eocd + 10, true);
    let p = dv.getUint32(eocd + 16, true);
    if (count === 0xFFFF || p === 0xFFFFFFFF) throw new Error('O .zip é grande demais para abrir aqui. Descompacte no computador e selecione os arquivos.');
    const out = [];
    for (let k = 0; k < count; k++) {
      if (dv.getUint32(p, true) !== 0x02014b50) break;
      const flags = dv.getUint16(p + 8, true), method = dv.getUint16(p + 10, true), csize = dv.getUint32(p + 20, true);
      const nlen = dv.getUint16(p + 28, true), xlen = dv.getUint16(p + 30, true), clen = dv.getUint16(p + 32, true), off = dv.getUint32(p + 42, true);
      const raw = new Uint8Array(buf, p + 46, nlen);
      let name;
      try { name = new TextDecoder('utf-8', { fatal: !(flags & 0x800) }).decode(raw); } catch (e) { name = new TextDecoder('windows-1252').decode(raw); }
      if (csize === 0xFFFFFFFF || off === 0xFFFFFFFF) throw new Error('O .zip é grande demais para abrir aqui. Descompacte no computador e selecione os arquivos.');
      out.push({ name, method, csize, off });
      p += 46 + nlen + xlen + clen;
    }
    return out;
  }
  function zipBlob(buf, e) {
    const dv = new DataView(buf);
    const lnlen = dv.getUint16(e.off + 26, true), lxlen = dv.getUint16(e.off + 28, true);
    const data = new Uint8Array(buf, e.off + 30 + lnlen + lxlen, e.csize);
    if (e.method === 0) return Promise.resolve(new Blob([data]));
    if (e.method !== 8) return Promise.reject(new Error('Compactação não suportada.'));
    return new Response(new Blob([data]).stream().pipeThrough(new DecompressionStream('deflate-raw'))).blob();
  }
  async function unzipEntry(buf, name) {
    const e = listZip(buf).find(x => x.name === name);
    if (!e) throw new Error('Arquivo Word sem texto.');
    return (await zipBlob(buf, e)).text();
  }
  async function docxToText(file) {
    const xml = await unzipEntry(await file.arrayBuffer(), 'word/document.xml');
    const doc = new DOMParser().parseFromString(xml, 'application/xml');
    const W = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
    return [...doc.getElementsByTagNameNS(W, 'p')].map(pp => {
      let s = '';
      pp.querySelectorAll('*').forEach(el => {
        if (el.namespaceURI !== W) return;
        if (el.localName === 't') s += el.textContent;
        else if (el.localName === 'tab') s += '\t';
        else if (el.localName === 'br') s += '\n';
      });
      return s;
    }).join('\n').replace(/\n{3,}/g, '\n\n').trim();
  }
  let pdfjsPromise = null;
  async function pdfToText(file) {
    if (!pdfjsPromise) pdfjsPromise = import(new URL('vendor/pdfjs/pdf.min.mjs', location.href).href).then(m => {
      m.GlobalWorkerOptions.workerSrc = new URL('vendor/pdfjs/pdf.worker.min.mjs', location.href).href; return m;
    });
    const pdfjs = await pdfjsPromise;
    const doc = await pdfjs.getDocument({ data: new Uint8Array(await file.arrayBuffer()) }).promise;
    const pages = [];
    for (let i = 1; i <= Math.min(doc.numPages, 200); i++) {
      const page = await doc.getPage(i);
      const tc = await page.getTextContent();
      let line = '', lastY = null;
      const lines = [];
      tc.items.forEach(it => {
        const y = it.transform ? Math.round(it.transform[5]) : null;
        if (lastY !== null && y !== null && Math.abs(y - lastY) > 2) { lines.push(line); line = ''; }
        line += it.str; if (it.hasEOL) { lines.push(line); line = ''; }
        lastY = y;
      });
      if (line) lines.push(line);
      pages.push(lines.join('\n').replace(/[ \t]+\n/g, '\n').trim());
    }
    return pages.filter(Boolean).join('\n\n');
  }
  const DOCX = 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
  const DOC = 'application/msword'; // Word antigo: guardado como anexo, sem leitura do texto
  async function prepareFile(file) {
    const name = file.name || 'arquivo';
    let mime = file.type || '';
    if (/\.docx$/i.test(name)) mime = DOCX;
    else if (/\.pdf$/i.test(name)) mime = 'application/pdf';
    else if (/\.txt$/i.test(name)) mime = 'text/plain';
    else if (/\.doc$/i.test(name)) mime = DOC;
    const out = { name, mime, text: '' };
    if (/^image\//.test(mime)) {
      // fotos: JPEG de até 2000 px
      const url = URL.createObjectURL(file);
      try {
        const img = await new Promise((res, rej) => { const i = new Image(); i.onload = () => res(i); i.onerror = () => rej(new Error(`Não foi possível ler “${name}”.`)); i.src = url; });
        const sc = Math.min(1, 2000 / Math.max(img.width, img.height));
        const c = document.createElement('canvas'); c.width = Math.round(img.width * sc); c.height = Math.round(img.height * sc);
        const ctx = c.getContext('2d'); ctx.fillStyle = '#fff'; ctx.fillRect(0, 0, c.width, c.height); ctx.drawImage(img, 0, 0, c.width, c.height);
        const blob = await new Promise(res => c.toBlob(res, 'image/jpeg', 0.85));
        return { name: name.replace(/\.[^.]+$/, '') + '.jpg', mime: 'image/jpeg', data: await blobToBase64(blob), size: blob.size, text: '' };
      } finally { URL.revokeObjectURL(url); }
    }
    if (![DOCX, DOC, 'application/pdf', 'text/plain'].includes(mime)) throw new Error(`“${name}”: envie PDF, Word, texto (.txt) ou foto.`);
    if (file.size > 10 * 1024 * 1024) throw new Error(`“${name}” passa de 10 MB.`);
    try {
      if (mime === DOCX) out.text = await docxToText(file);
      else if (mime === 'text/plain') out.text = (await file.text()).trim();
      else if (mime === DOC) out.text = '';
      else out.text = await pdfToText(file);
    } catch (e) { out.text = ''; }
    out.data = await blobToBase64(file);
    out.size = file.size;
    return out;
  }

  async function openFile(id) {
    try {
      const r = await api('getFile', { id });
      const bin = atob(r.file.data), bytes = new Uint8Array(bin.length);
      for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
      const url = URL.createObjectURL(new Blob([bytes], { type: r.file.mime }));
      const viewable = /^(application\/pdf|image\/|text\/plain)/.test(r.file.mime);
      if (viewable && window.open(url, '_blank')) { setTimeout(() => URL.revokeObjectURL(url), 60000); return; }
      const a = document.createElement('a');
      a.href = url; a.download = r.file.name; document.body.appendChild(a); a.click(); a.remove();
      setTimeout(() => URL.revokeObjectURL(url), 5000);
    } catch (e) { B().handleApiError(e); }
  }

  // ---------------------------------------------------------------------------
  // Modais (criados aqui para não mexer no HTML principal)
  // ---------------------------------------------------------------------------
  const X_ICON = '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><line x1="18" y1="6" x2="6" y2="18"/><line x1="6" y1="6" x2="18" y2="18"/></svg>';
  function buildModals() {
    const wrap = document.createElement('div');
    wrap.innerHTML = `
  <div class="modal-overlay" id="modal-cs-ata" role="dialog" aria-modal="true" aria-labelledby="modal-cs-ata-title">
    <div class="modal-box cs-modal-wide">
      <div class="modal-header"><h4 class="modal-title" id="modal-cs-ata-title">Nova ata</h4><button class="btn-icon" data-cs-close aria-label="Fechar">${X_ICON}</button></div>
      <form id="form-cs-ata" novalidate>
        <input type="hidden" id="cs-ata-id">
        <div class="form-row">
          <div class="form-group"><label class="form-label" for="cs-ata-number">Nº da ata</label><input id="cs-ata-number" class="form-control" maxlength="20" inputmode="numeric" placeholder="Ex.: 245"></div>
          <div class="form-group"><label class="form-label" for="cs-ata-date">Data da reunião <span class="req">*</span></label><input type="date" id="cs-ata-date" class="form-control" required></div>
          <div class="form-group"><label class="form-label" for="cs-ata-time">Hora</label><input type="time" id="cs-ata-time" class="form-control"></div>
        </div>
        <div class="form-row">
          <div class="form-group"><label class="form-label" for="cs-ata-kind">Reunião</label><select id="cs-ata-kind" class="form-control"><option value="ordinaria">Ordinária</option><option value="extraordinaria">Extraordinária</option></select></div>
          <div class="form-group"><label class="form-label" for="cs-ata-format">Livro</label><select id="cs-ata-format" class="form-control"><option value="digital">Digital (impresso)</option><option value="manuscrito">Manuscrito</option></select></div>
          <div class="form-group"><label class="form-label" for="cs-ata-status">Situação</label><select id="cs-ata-status" class="form-control"><option value="rascunho">Rascunho</option><option value="aprovada">Aprovada pelo Conselho</option></select></div>
        </div>
        <div class="form-row">
          <div class="form-group"><label class="form-label" for="cs-ata-book">Nº do livro</label><input id="cs-ata-book" class="form-control" maxlength="20"></div>
          <div class="form-group"><label class="form-label" for="cs-ata-pages">Folhas</label><input id="cs-ata-pages" class="form-control" maxlength="40" placeholder="Ex.: 12 a 14"></div>
        </div>
        <div class="form-row">
          <div class="form-group"><label class="form-label" for="cs-ata-president">Presidente</label><input id="cs-ata-president" class="form-control" maxlength="120"></div>
          <div class="form-group"><label class="form-label" for="cs-ata-secretary">Secretário</label><input id="cs-ata-secretary" class="form-control" maxlength="120"></div>
        </div>
        <div class="form-group">
          <label class="form-label">Arquivo da ata (PDF, Word .docx, .txt ou fotos)</label>
          <ul class="cs-files" id="cs-ata-files"></ul>
          <label class="btn btn-secondary btn-sm cs-attach">+ Escolher arquivo<input type="file" id="cs-ata-file" multiple hidden accept=".pdf,.docx,.doc,.txt,image/*,application/pdf"></label>
          <p class="form-hint">Ao anexar Word, .txt ou PDF com texto, o sistema copia o texto para o campo abaixo, para a conferência automática.</p>
        </div>
        <div class="form-group">
          <label class="form-label" for="cs-ata-body">Texto da ata</label>
          <textarea id="cs-ata-body" class="form-control cs-textarea" rows="12" placeholder="Cole aqui o texto da ata (opcional, se anexou o arquivo)."></textarea>
        </div>
        <div class="form-group"><label class="form-label" for="cs-ata-notes">Observações</label><textarea id="cs-ata-notes" class="form-control" rows="2" maxlength="2000"></textarea></div>
        <div class="modal-footer">
          <button type="button" class="btn btn-secondary" data-cs-close>Cancelar</button>
          <button type="submit" class="btn btn-primary" id="btn-cs-save">Salvar</button>
        </div>
      </form>
    </div>
  </div>
  <div class="modal-overlay" id="modal-cs-import" role="dialog" aria-modal="true" aria-labelledby="modal-cs-import-title">
    <div class="modal-box cs-modal-wide">
      <div class="modal-header"><h4 class="modal-title" id="modal-cs-import-title">Importar atas em lote</h4><button class="btn-icon" data-cs-close aria-label="Fechar">${X_ICON}</button></div>
      <p class="modal-text">No Google Drive, clique com o botão direito na pasta das atas e escolha <strong>Fazer download</strong>. O Drive gera um arquivo <code>.zip</code>: selecione-o aqui (ou selecione vários PDFs e arquivos do Word de uma vez). O número e a data de cada ata são lidos do nome do arquivo, como em “Ata número 179 do conselho da IPF - 21-01-2025.pdf”.</p>
      <label class="btn btn-secondary cs-attach">Escolher .zip ou arquivos<input type="file" id="cs-import-file" multiple hidden accept=".zip,.pdf,.docx,.doc,application/zip,application/pdf"></label>
      <p class="form-hint" id="cs-import-status"></p>
      <div class="cs-import-list" id="cs-import-list"></div>
      <div class="modal-footer"><button type="button" class="btn btn-secondary" data-cs-close>Fechar</button>
        <button type="button" class="btn btn-primary" id="btn-cs-import-go" disabled>Importar</button></div>
    </div>
  </div>
  <div class="modal-overlay" id="modal-cs-doc" role="dialog" aria-modal="true" aria-labelledby="modal-cs-doc-title">
    <div class="modal-box cs-modal-wide">
      <div class="modal-header"><h4 class="modal-title" id="modal-cs-doc-title">Registrar documento</h4><button class="btn-icon" data-cs-close aria-label="Fechar">${X_ICON}</button></div>
      <form id="form-cs-doc" novalidate>
        <input type="hidden" id="cs-doc-id"><input type="hidden" id="cs-doc-dir">
        <div class="form-group"><label class="form-label" for="cs-doc-subject">Assunto <span class="req">*</span></label><input id="cs-doc-subject" class="form-control" maxlength="300" placeholder="Ex.: Pedido de carta de transferência de Fulano"></div>
        <div class="form-row">
          <div class="form-group"><label class="form-label" for="cs-doc-date" id="cs-doc-date-l">Recebido em <span class="req">*</span></label><input type="date" id="cs-doc-date" class="form-control"></div>
          <div class="form-group"><label class="form-label" for="cs-doc-kind">Tipo</label><select id="cs-doc-kind" class="form-control"></select></div>
          <div class="form-group" id="cs-doc-number-g"><label class="form-label" for="cs-doc-number">Número</label><input id="cs-doc-number" class="form-control" maxlength="40" placeholder="Ex.: 001/2026"></div>
        </div>
        <div class="form-row">
          <div class="form-group"><label class="form-label" for="cs-doc-sender" id="cs-doc-sender-l">Remetente</label><input id="cs-doc-sender" class="form-control" maxlength="160" placeholder="Pessoa, igreja ou concílio"></div>
          <div class="form-group"><label class="form-label" for="cs-doc-statusf">Situação</label><select id="cs-doc-statusf" class="form-control"></select></div>
          <div class="form-group"><label class="form-label" for="cs-doc-ata">Tratado na ata nº</label><input id="cs-doc-ata" class="form-control" maxlength="40" inputmode="numeric"></div>
        </div>
        <div class="form-group"><label class="form-label">Arquivos (PDF, Word ou foto)</label>
          <ul class="cs-files" id="cs-doc-files"></ul>
          <label class="btn btn-secondary btn-sm cs-attach" id="cs-doc-attach">+ Anexar arquivo<input type="file" id="cs-doc-file" multiple hidden accept=".pdf,.docx,.doc,.txt,image/*,application/pdf"></label></div>
        <div class="form-group"><label class="form-label" for="cs-doc-notes">Observações e encaminhamento</label><textarea id="cs-doc-notes" class="form-control" rows="3" maxlength="4000"></textarea></div>
        <div class="modal-footer">
          <button type="button" class="btn btn-secondary cs-danger-btn" id="btn-cs-doc-del">Excluir</button>
          <button type="button" class="btn btn-secondary" data-cs-close>Fechar</button>
          <button type="submit" class="btn btn-primary" id="btn-cs-doc-save">Salvar</button>
        </div>
      </form>
    </div>
  </div>
  <div class="modal-overlay" id="modal-cs-claude" role="dialog" aria-modal="true" aria-labelledby="modal-cs-claude-title">
    <div class="modal-box">
      <div class="modal-header"><h4 class="modal-title" id="modal-cs-claude-title">Revisar no Claude</h4><button class="btn-icon" data-cs-close aria-label="Fechar">${X_ICON}</button></div>
      <ol class="cs-steps" id="cs-claude-steps"></ol>
      <div class="modal-footer"><button type="button" class="btn btn-secondary" data-cs-close>Fechar</button></div>
    </div>
  </div>
  <div class="modal-overlay" id="modal-cs-paste" role="dialog" aria-modal="true" aria-labelledby="modal-cs-paste-title">
    <div class="modal-box cs-modal-wide">
      <div class="modal-header"><h4 class="modal-title" id="modal-cs-paste-title">Colar resposta do Claude</h4><button class="btn-icon" data-cs-close aria-label="Fechar">${X_ICON}</button></div>
      <p class="modal-text">No Claude, copie a resposta inteira (o bloco que começa com <code>{</code>) e cole aqui. A revisão fica guardada na ata para o Conselho consultar.</p>
      <div class="form-group"><label class="form-label sr-only" for="cs-paste-text">Resposta do Claude</label>
        <textarea id="cs-paste-text" class="form-control cs-textarea" rows="12" placeholder='{"parecer": "...", "resumo": "...", "ajustes": [...]}'></textarea></div>
      <div class="modal-footer"><button type="button" class="btn btn-secondary" data-cs-close>Cancelar</button>
        <button type="button" class="btn btn-primary" id="btn-cs-paste-save">Gravar revisão</button></div>
    </div>
  </div>`;
    document.body.appendChild(wrap);
    wrap.querySelectorAll('[data-cs-close]').forEach(el => el.addEventListener('click', () => B().closeModal(el.closest('.modal-overlay'))));
    wrap.querySelectorAll('.modal-overlay').forEach(m => m.addEventListener('mousedown', (e) => { if (e.target === m) B().closeModal(m); }));
    $('cs-ata-file').addEventListener('change', async (e) => { await addPending(e.target.files); e.target.value = ''; });
    $('form-cs-ata').addEventListener('submit', (e) => { e.preventDefault(); saveAta(); });
    $('btn-cs-paste-save').addEventListener('click', savePaste);
    $('cs-import-file').addEventListener('change', async (e) => { const fl = Array.from(e.target.files || []); e.target.value = ''; await readImport(fl); });
    $('btn-cs-import-go').addEventListener('click', runImport);
    $('form-cs-doc').addEventListener('submit', (e) => { e.preventDefault(); saveDoc(); });
    $('cs-doc-file').addEventListener('change', async (e) => {
      for (const f of Array.from(e.target.files || [])) {
        try { S.docPending.push(await prepareFile(f)); } catch (err) { B().showToast(err.message, 'error'); }
      }
      e.target.value = ''; renderDocFiles();
    });
    $('cs-doc-files').addEventListener('click', async (e) => {
      const b = e.target.closest('[data-drop-doc]');
      if (b) { S.docPending.splice(Number(b.dataset.dropDoc), 1); renderDocFiles(); }
    });
    $('btn-cs-doc-del').addEventListener('click', async () => {
      const id = $('cs-doc-id').value;
      if (!id || !await B().confirmDialog('Excluir este documento e os arquivos dele? Não dá para desfazer.', { title: 'Excluir documento', okLabel: 'Excluir', danger: true })) return;
      if (await call('deleteDoc', { id }, 'Documento excluído.')) { B().closeModal($('modal-cs-doc')); render(); }
    });
    $('cs-ata-files').addEventListener('click', (e) => {
      const b = e.target.closest('[data-drop]');
      if (b) { S.pending.splice(Number(b.dataset.drop), 1); renderPending(); }
    });
  }

  function renderPending() {
    const saved = S.openId && S.ata && $('cs-ata-id').value ? S.ata.files : [];
    $('cs-ata-files').innerHTML = saved.map(f => `<li><span class="grow">📎 ${esc(f.name)} <span class="muted">· já anexado</span></span></li>`).join('')
      + S.pending.map((f, i) => `<li><span class="grow">⏳ ${esc(f.name)} <span class="muted">· ${kb(f.size)} · será enviado ao salvar</span></span>
        <button type="button" class="btn-icon danger" data-drop="${i}" aria-label="Remover" title="Remover">${B().icons.trash}</button></li>`).join('')
      || '<li><span class="grow muted">Nenhum arquivo.</span></li>';
  }
  async function addPending(fileList) {
    const body = $('cs-ata-body');
    for (const f of Array.from(fileList || [])) {
      try {
        B().showToast(`Lendo “${f.name}”…`);
        const p = await prepareFile(f);
        S.pending.push(p);
        if (p.text && p.text.length > 80 && !body.value.trim()) {
          body.value = p.text;
          B().showToast('Texto da ata copiado do arquivo. Confira antes de salvar.');
        } else if (p.mime === 'application/pdf' && !p.text) {
          B().showToast('PDF sem texto (digitalizado). A revisão dele será pelo Claude.', 'info');
        }
      } catch (e) { B().showToast(e.message, 'error'); }
    }
    renderPending();
  }

  function openAtaModal(a) {
    if (!edit()) return;
    S.pending = [];
    $('form-cs-ata').reset();
    $('modal-cs-ata-title').textContent = a ? 'Editar ata' : 'Nova ata';
    $('cs-ata-id').value = a ? a.id : '';
    $('cs-ata-number').value = a ? a.number : '';
    $('cs-ata-date').value = a ? a.date : B().todayISO();
    $('cs-ata-time').value = a ? a.time : '';
    $('cs-ata-kind').value = a ? a.kind : 'ordinaria';
    $('cs-ata-format').value = a ? a.format : 'digital';
    $('cs-ata-status').value = a ? a.status : 'rascunho';
    $('cs-ata-book').value = a ? a.book : (S.atas[0] ? S.atas[0].book : '');
    $('cs-ata-pages').value = a ? a.pages : '';
    $('cs-ata-president').value = a ? a.president : (S.atas[0] ? S.atas[0].president : '');
    $('cs-ata-secretary').value = a ? a.secretary : (S.atas[0] ? S.atas[0].secretary : '');
    $('cs-ata-body').value = a ? (a.body || '') : '';
    $('cs-ata-notes').value = a ? a.notes : '';
    if (!a) {
      const last = S.atas.map(x => parseInt(x.number, 10)).filter(n => n > 0).sort((x, y) => y - x)[0];
      if (last) $('cs-ata-number').value = String(last + 1);
    }
    renderPending();
    B().openModal('modal-cs-ata', $('cs-ata-number'));
  }

  async function saveAta() {
    const id = $('cs-ata-id').value;
    const p = {
      id, number: $('cs-ata-number').value.trim(), date: $('cs-ata-date').value, time: $('cs-ata-time').value,
      kind: $('cs-ata-kind').value, format: $('cs-ata-format').value, status: $('cs-ata-status').value,
      book: $('cs-ata-book').value.trim(), pages: $('cs-ata-pages').value.trim(),
      president: $('cs-ata-president').value.trim(), secretary: $('cs-ata-secretary').value.trim(),
      body: $('cs-ata-body').value.replace(/\r\n/g, '\n').trim(), notes: $('cs-ata-notes').value.trim()
    };
    if (!p.date) { B().showToast('Informe a data da reunião.', 'error'); $('cs-ata-date').focus(); return; }
    if (!id && !p.body && !S.pending.length) { B().showToast('Anexe o arquivo da ata ou cole o texto.', 'error'); return; }
    const btn = $('btn-cs-save');
    btn.disabled = true; btn.textContent = 'Salvando…';
    try {
      const r = await call('upsertAta', p);
      if (!r || !r.ata) return;
      const ataId = r.ata.id;
      S.openId = ataId; S.ata = r.ata;
      for (const f of S.pending) {
        btn.textContent = `Enviando ${f.name}…`;
        const s = await call('uploadFile', { ataId, name: f.name, mime: f.mime, data: f.data });
        if (!s) { render(); return; }
      }
      S.pending = [];
      B().closeModal($('modal-cs-ata'));
      B().showToast(id ? 'Ata atualizada.' : 'Ata guardada. Veja a conferência automática abaixo.');
      render();
      window.scrollTo(0, 0);
    } finally { btn.disabled = false; btn.textContent = 'Salvar'; }
  }


  // ---------------------------------------------------------------------------
  // Importação em lote (pasta do Drive baixada como .zip, ou vários arquivos)
  // ---------------------------------------------------------------------------
  const IMP = { items: [], busy: false };
  function parseAtaName(path) {
    const base = path.split('/').pop().replace(/\.[^.]+$/, '');
    const n = base.match(/n[uú]m(?:ero)?\.?\s*(\d{1,4})/i) || base.match(/\bata\s*(?:n\s*[ºo°.]?\s*)?(\d{1,4})\b/i);
    const d = base.match(/(?:^|\D)(\d{1,2})[-_.\/ ](\d{1,2})[-_.\/ ](\d{4}|\d{2})(?!\d)/);
    let date = '';
    if (d) {
      const y = d[3].length === 2 ? '20' + d[3] : d[3], m = +d[2], dd = +d[1];
      if (m >= 1 && m <= 12 && dd >= 1 && dd <= 31) date = `${y}-${String(m).padStart(2, '0')}-${String(dd).padStart(2, '0')}`;
    }
    return { base, number: n ? String(parseInt(n[1], 10)) : '', date, kind: /extraordin/i.test(base) ? 'extraordinaria' : 'ordinaria' };
  }
  const IMP_EXT = /\.(pdf|docx|doc)$/i;
  function impKey(it) { return it.number ? 'n' + it.number + '|' + it.date : 'd' + it.date + '|' + B().normalize(it.base); }
  function findExisting(it) {
    return S.atas.find(a => it.number ? (String(a.number).trim() === it.number && (!it.date || a.date === it.date)) : (a.date === it.date && !a.number));
  }
  async function readImport(fileList) {
    if (IMP.busy) return;
    const st = $('cs-import-status');
    const found = [];
    for (const f of fileList) {
      try {
        if (/\.zip$/i.test(f.name) || f.type === 'application/zip' || f.type === 'application/x-zip-compressed') {
          st.textContent = `Abrindo “${f.name}”…`;
          const buf = await f.arrayBuffer();
          for (const e of listZip(buf)) {
            const nm = e.name.split('/').pop();
            if (!IMP_EXT.test(nm) || nm.startsWith('.') || e.name.startsWith('__MACOSX')) continue;
            found.push({ path: e.name, name: nm, size: e.csize, getBlob: () => zipBlob(buf, e) });
          }
        } else if (IMP_EXT.test(f.name)) {
          found.push({ path: f.webkitRelativePath || f.name, name: f.name, size: f.size, getBlob: () => Promise.resolve(f) });
        }
      } catch (err) { B().showToast(err.message, 'error'); }
    }
    const seen = new Set(IMP.items.map(i => i.path));
    found.forEach(x => { if (!seen.has(x.path)) IMP.items.push(Object.assign(x, parseAtaName(x.path), { state: '' })); });
    IMP.items.sort((a, b) => (a.date || '9').localeCompare(b.date || '9') || (+a.number || 0) - (+b.number || 0));
    renderImport();
  }
  function impPlan() {
    const groups = new Map();
    IMP.items.forEach(it => {
      if (it.state === 'feito') return;
      if (!it.date) { it.plan = 'skip'; it.why = 'sem data no nome'; return; }
      const ex = findExisting(it);
      if (ex && ex.files.length) { it.plan = 'skip'; it.why = 'já está no sistema'; return; }
      it.plan = ex ? 'attach' : 'new'; it.why = ex ? 'anexar à ata já cadastrada' : 'nova';
      const k = impKey(it);
      if (!groups.has(k)) groups.set(k, { existing: ex, items: [] });
      groups.get(k).items.push(it);
    });
    return groups;
  }
  function renderImport() {
    const groups = impPlan();
    const n = groups.size, files = [...groups.values()].reduce((s, g) => s + g.items.length, 0);
    const skip = IMP.items.filter(i => i.plan === 'skip' && i.state !== 'feito').length;
    if (!IMP.busy) $('cs-import-status').textContent = IMP.items.length
      ? `${IMP.items.length} arquivo${IMP.items.length > 1 ? 's' : ''} encontrado${IMP.items.length > 1 ? 's' : ''}: ${n} ata${n === 1 ? '' : 's'} para importar${skip ? `, ${skip} ignorado${skip > 1 ? 's' : ''}` : ''}.` : '';
    const btn = $('btn-cs-import-go');
    btn.disabled = IMP.busy || !n;
    btn.textContent = IMP.busy ? 'Importando…' : n ? `Importar ${n} ata${n === 1 ? '' : 's'} (${files} arquivo${files === 1 ? '' : 's'})` : 'Importar';
    const tag = (it) => it.state === 'feito' ? chip('ok', 'Importada') : it.state === 'erro' ? chip('bad', it.err || 'Erro')
      : it.state === 'andamento' ? chip('check', 'Enviando…') : it.plan === 'skip' ? chip('na', it.why) : chip(it.plan === 'new' ? 'ok' : 'check', it.why);
    $('cs-import-list').innerHTML = IMP.items.length ? `<table class="cs-import-table"><thead><tr><th>Nº</th><th>Data</th><th>Arquivo</th><th></th></tr></thead><tbody>${IMP.items.map(it => `<tr>
      <td>${esc(it.number || '—')}</td><td>${it.date ? esc(B().formatDatePt(it.date)) : '—'}</td><td class="cs-import-name">${esc(it.name)}</td><td>${tag(it)}</td></tr>`).join('')}</tbody></table>` : '';
  }
  function openImport() {
    if (!edit()) return;
    if (!IMP.busy) IMP.items = IMP.items.filter(i => i.state !== 'feito');
    renderImport();
    B().openModal('modal-cs-import');
  }
  async function runImport() {
    if (IMP.busy) return;
    const groups = [...impPlan().values()];
    if (!groups.length) return;
    IMP.busy = true;
    let made = 0, fail = 0, done = 0;
    const st = $('cs-import-status');
    try {
      for (const g of groups) {
        done++;
        st.textContent = `Importando ${done} de ${groups.length}… Não feche esta janela.`;
        g.items.forEach(it => { it.state = 'andamento'; });
        renderImport();
        try {
          const prepared = [];
          for (const it of g.items) {
            const blob = await it.getBlob();
            prepared.push(await prepareFile(new File([blob], it.name, { type: blob.type || '' })));
          }
          const first = g.items[0];
          let ataId = g.existing && g.existing.id;
          const text = (prepared.find(p => p.text && p.text.length > 80) || {}).text || '';
          if (!ataId) {
            const r = await api('upsertAta', {
              id: '', number: first.number, date: first.date, time: '', kind: first.kind, format: 'digital', status: 'aprovada',
              book: '', pages: '', president: '', secretary: '', body: text,
              notes: 'Importada do Google Drive: ' + g.items.map(i => i.name).join(', ')
            });
            ataId = r.ata.id;
          } else if (text && !g.existing.hasBody) {
            const full = await api('getAta', { id: ataId });
            if (full.ata && !full.ata.body) await api('upsertAta', { ...full.ata, body: text });
          }
          for (const p of prepared) await api('uploadFile', { ataId, name: p.name, mime: p.mime, data: p.data });
          g.items.forEach(it => { it.state = 'feito'; });
          made++;
        } catch (e) {
          if (e.code === 'AUTH') { B().handleApiError(e); break; }
          g.items.forEach(it => { it.state = 'erro'; it.err = e.message; });
          fail++;
        }
      }
    } finally {
      IMP.busy = false;
      try { await api('list'); } catch (e) { /* mantém a lista anterior */ }
      renderImport();
      st.textContent = `Pronto: ${made} ata${made === 1 ? '' : 's'} importada${made === 1 ? '' : 's'}` + (fail ? `, ${fail} com erro (veja na lista).` : '.');
      B().showToast(`${made} ata${made === 1 ? '' : 's'} importada${made === 1 ? '' : 's'}.`);
      render();
    }
  }


  // ---------------------------------------------------------------------------
  // Documentos recebidos pelo Conselho
  // ---------------------------------------------------------------------------
  const DOC_KIND = { carta: 'Carta', oficio: 'Ofício', requerimento: 'Requerimento', transferencia: 'Carta de transferência',
    pedido: 'Pedido de membro', relatorio: 'Relatório', convite: 'Convite', comunicado: 'Comunicado do Presbitério', outro: 'Outro' };
  const DOC_KIND_OUT = { oficio: 'Ofício', carta: 'Carta', transferencia: 'Carta de transferência', certidao: 'Certidão / declaração',
    convocacao: 'Convocação', comunicado: 'Comunicado', relatorio: 'Relatório ao Presbitério', resposta: 'Resposta a documento', outro: 'Outro' };
  const DOC_STATUS_IN = { recebido: { label: 'Recebido', cls: 'check' }, em_analise: { label: 'Em análise', cls: 'check' },
    respondido: { label: 'Respondido', cls: 'ok' }, arquivado: { label: 'Arquivado', cls: 'na' } };
  const DOC_STATUS_OUT = { rascunho: { label: 'Rascunho', cls: 'na' }, enviado: { label: 'Enviado', cls: 'check' },
    respondido: { label: 'Respondido', cls: 'ok' }, arquivado: { label: 'Arquivado', cls: 'na' } };
  const docOut = (dir) => (dir || S.docDir) === 'emitido';
  const kindsOf = (dir) => docOut(dir) ? DOC_KIND_OUT : DOC_KIND;
  const statusOf = (dir) => docOut(dir) ? DOC_STATUS_OUT : DOC_STATUS_IN;
  const DOC_STATUS = Object.assign({}, DOC_STATUS_OUT, DOC_STATUS_IN);
  const docDir = (d) => d.direction === 'emitido' ? 'emitido' : 'recebido';
  function renderDocs() {
    const q = B().normalize(S.docQ), out = docOut(), ST = statusOf(), KD = kindsOf();
    const all = S.docs.filter(d => docDir(d) === S.docDir);
    const open = out ? ['rascunho', 'enviado'] : ['recebido', 'em_analise'];
    const rows = all.filter(d => (!S.docStatus || (S.docStatus === 'abertos' ? open.includes(d.status) : d.status === S.docStatus)) &&
      (!q || B().normalize([d.subject, d.sender, d.number, KD[d.kind] || d.kind, d.notes, d.ataRef, B().formatDatePt(d.date)].join(' ')).includes(q)));
    const cnt = (f) => all.filter(f).length;
    const kpi = (v, l) => `<div class="card stat-card"><div><div class="stat-val" style="font-size:1.25rem">${v}</div><div class="stat-lbl">${l}</div></div></div>`;
    const seg = `<div class="cs-seg" role="tablist">${[['recebido', 'Recebidos'], ['emitido', 'Emitidos']].map(([k, l]) => `<button type="button" role="tab" aria-selected="${S.docDir === k}" class="${S.docDir === k ? 'active' : ''}" data-cs="doc-dir" data-id="${k}">${l} <span class="muted">${S.docs.filter(d => docDir(d) === k).length}</span></button>`).join('')}</div>`;
    return seg + `<div class="kpi-grid">${kpi(all.length, out ? 'Documentos emitidos' : 'Documentos recebidos')}${kpi(cnt(d => open.includes(d.status)), out ? 'Rascunhos e enviados' : 'Aguardando o Conselho')}${kpi(cnt(d => d.status === 'respondido'), 'Respondidos')}${kpi(cnt(d => d.status === 'arquivado'), 'Arquivados')}</div>
      <div class="card filter-panel"><div class="filter-row split">
        <div class="search-box">
          <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><circle cx="11" cy="11" r="8"/><line x1="21" y1="21" x2="16.65" y2="16.65"/></svg>
          <label for="cs-doc-search" class="sr-only">Buscar documento</label>
          <input type="search" id="cs-doc-search" class="form-control" placeholder="Buscar por assunto, nome, número ou data…" value="${esc(S.docQ)}">
        </div>
        <div class="filter-item"><label for="cs-doc-status">Situação</label>
          <select id="cs-doc-status" class="form-control"><option value="">Todas</option><option value="abertos" ${S.docStatus === 'abertos' ? 'selected' : ''}>${out ? 'Rascunhos e enviados' : 'Aguardando o Conselho'}</option>${Object.entries(ST).map(([k, v]) => `<option value="${k}" ${S.docStatus === k ? 'selected' : ''}>${v.label}</option>`).join('')}</select></div>
        ${edit() ? `<button type="button" class="btn btn-primary" data-cs="doc-new">${out ? '+ Registrar documento emitido' : '+ Registrar documento recebido'}</button>` : ''}
      </div></div>
      ${rows.length ? `<div class="cs-list">${rows.map(d => `
        <button type="button" class="card cs-row" data-cs="doc-open" data-id="${esc(d.id)}">
          <span class="cs-row-main"><span class="cell-strong">${d.number ? esc((KD[d.kind] || '') + ' nº ' + d.number) + ' · ' : ''}${esc(d.subject)}</span>
            <span class="cell-sub">${esc(KD[d.kind] || DOC_KIND[d.kind] || d.kind)}${d.sender ? (out ? ' · para ' : ' · de ') + esc(d.sender) : ''} · ${out ? 'emitido' : 'recebido'} em ${esc(B().formatDatePt(d.date))}${d.files.length ? ' · 📎 ' + d.files.length : ''}${d.ataRef ? ' · tratado na ata nº ' + esc(d.ataRef) : ''}</span></span>
          <span class="cs-row-tags">${chip((DOC_STATUS[d.status] || DOC_STATUS.recebido).cls, (DOC_STATUS[d.status] || DOC_STATUS.recebido).label)}</span>
          <span class="cs-row-go" aria-hidden="true">›</span>
        </button>`).join('')}</div>`
        : `<div class="card empty-state"><p class="cell-strong">${all.length ? 'Nenhum documento encontrado' : (out ? 'Nenhum documento emitido ainda' : 'Nenhum documento recebido ainda')}</p><p>${all.length ? 'Ajuste a busca ou a situação.' : out ? 'Guarde aqui os ofícios, cartas, certidões e cartas de transferência que o Conselho envia.' : (edit() ? 'Guarde aqui as cartas, ofícios, pedidos de transferência e requerimentos que chegam ao Conselho.' : 'O Secretário do Conselho registra aqui os documentos que chegam ao Conselho.')}</p></div>`}`;
  }
  function openDocModal(d) {
    const ro = !edit(), dir = d ? docDir(d) : S.docDir, out = dir === 'emitido';
    $('cs-doc-kind').innerHTML = Object.entries(kindsOf(dir)).map(([k, v]) => `<option value="${k}">${v}</option>`).join('');
    $('cs-doc-statusf').innerHTML = Object.entries(statusOf(dir)).map(([k, v]) => `<option value="${k}">${v.label}</option>`).join('');
    $('cs-doc-dir').value = dir;
    $('cs-doc-number-g').hidden = !out;
    $('cs-doc-date-l').innerHTML = (out ? 'Emitido em' : 'Recebido em') + ' <span class="req">*</span>';
    $('cs-doc-sender-l').textContent = out ? 'Destinatário' : 'Remetente';
    $('cs-doc-sender').placeholder = out ? 'Pessoa, igreja ou concílio que recebe' : 'Pessoa, igreja ou concílio';
    $('cs-doc-subject').placeholder = out ? 'Ex.: Carta de transferência de Fulano para a IP Central' : 'Ex.: Pedido de carta de transferência de Fulano';
    S.docPending = [];
    $('form-cs-doc').reset();
    $('modal-cs-doc-title').textContent = d ? (ro ? (out ? 'Documento emitido' : 'Documento recebido') : 'Editar documento') : (out ? 'Registrar documento emitido' : 'Registrar documento recebido');
    $('cs-doc-id').value = d ? d.id : '';
    $('cs-doc-date').value = d ? d.date : B().todayISO();
    $('cs-doc-kind').value = d ? d.kind : (out ? 'oficio' : 'carta');
    $('cs-doc-number').value = d ? d.number || '' : (out ? nextDocNumber() : '');
    $('cs-doc-sender').value = d ? d.sender : '';
    $('cs-doc-subject').value = d ? d.subject : '';
    $('cs-doc-statusf').value = d ? d.status : (out ? 'enviado' : 'recebido');
    $('cs-doc-ata').value = d ? d.ataRef : '';
    $('cs-doc-notes').value = d ? d.notes : '';
    $('form-cs-doc').querySelectorAll('input:not([type=hidden]),select,textarea').forEach(el => { el.disabled = ro; });
    $('cs-doc-attach').hidden = ro; $('btn-cs-doc-save').hidden = ro; $('btn-cs-doc-del').hidden = ro || !d;
    renderDocFiles();
    B().openModal('modal-cs-doc', ro ? null : $('cs-doc-subject'));
  }
  function nextDocNumber() {
    const y = String(new Date().getFullYear());
    const n = S.docs.filter(d => docDir(d) === 'emitido' && (d.date || '').startsWith(y)).map(d => parseInt(d.number, 10)).filter(x => x > 0);
    return String((n.length ? Math.max(...n) : 0) + 1).padStart(3, '0') + '/' + y;
  }
  function renderDocFiles() {
    const id = $('cs-doc-id').value, d = S.docs.find(x => x.id === id), files = d ? d.files : [];
    $('cs-doc-files').innerHTML = files.map(f => `<li><span class="grow">📎 ${esc(f.name)} <span class="muted">· ${kb(f.size)}</span></span>
        <button type="button" class="btn btn-secondary btn-sm" data-cs="file" data-id="${esc(f.id)}">Abrir</button>
        ${edit() ? `<button type="button" class="btn-icon danger" data-cs="doc-del-file" data-id="${esc(f.id)}" aria-label="Excluir arquivo" title="Excluir arquivo">${B().icons.trash}</button>` : ''}</li>`).join('')
      + S.docPending.map((f, i) => `<li><span class="grow">⏳ ${esc(f.name)} <span class="muted">· ${kb(f.size)} · será enviado ao salvar</span></span>
        <button type="button" class="btn-icon danger" data-drop-doc="${i}" aria-label="Remover" title="Remover">${B().icons.trash}</button></li>`).join('')
      || '<li><span class="grow muted">Nenhum arquivo.</span></li>';
  }
  async function saveDoc() {
    const p = { id: $('cs-doc-id').value, direction: $('cs-doc-dir').value, number: $('cs-doc-number').value.trim(), date: $('cs-doc-date').value, kind: $('cs-doc-kind').value, sender: $('cs-doc-sender').value.trim(),
      subject: $('cs-doc-subject').value.trim(), status: $('cs-doc-statusf').value, ataRef: $('cs-doc-ata').value.trim(), notes: $('cs-doc-notes').value.trim() };
    if (!p.subject) { B().showToast('Informe o assunto do documento.', 'error'); $('cs-doc-subject').focus(); return; }
    if (!p.date) { B().showToast('Informe a data do documento.', 'error'); return; }
    const btn = $('btn-cs-doc-save');
    btn.disabled = true; btn.textContent = 'Salvando…';
    try {
      const r = await call('upsertDoc', p);
      if (!r) return;
      for (const f of S.docPending) {
        btn.textContent = `Enviando ${f.name}…`;
        if (!await call('uploadDocFile', { docId: r.docId, name: f.name, mime: f.mime, data: f.data })) { render(); return; }
      }
      S.docPending = [];
      B().closeModal($('modal-cs-doc'));
      B().showToast(p.id ? 'Documento atualizado.' : 'Documento registrado.');
      render();
    } finally { btn.disabled = false; btn.textContent = 'Salvar'; }
  }

  async function openClaude() {
    const a = S.ata;
    if (!a) return;
    if (!a.body && !a.files.length) { B().showToast('Anexe o arquivo ou cole o texto da ata primeiro.', 'error'); return; }
    const copied = await copyText(claudePrompt(a));
    const link = localStorage.getItem(CLAUDE_LINK_KEY) || 'https://claude.ai/new';
    const anexos = a.files.filter(f => !/text\/plain|wordprocessingml/.test(f.mime));
    $('cs-claude-steps').innerHTML = `
      <li>${copied ? '<strong>Pedido copiado.</strong> Já está na área de transferência, com a ata e as regras.' : 'Não consegui copiar sozinho.'}
        <button type="button" class="btn btn-secondary btn-sm" data-cs="copy-prompt">Copiar de novo</button></li>
      ${anexos.length && !a.body ? `<li>Baixe o arquivo da ata para anexar no Claude: ${anexos.map(f => `<button type="button" class="btn btn-secondary btn-sm" data-cs="file" data-id="${esc(f.id)}">${esc(f.name)}</button>`).join(' ')}</li>` : ''}
      <li><a class="btn btn-primary btn-sm" href="${esc(link)}" target="_blank" rel="noopener">Abrir o Claude</a> ${localStorage.getItem(CLAUDE_LINK_KEY) ? '(no projeto Atas do Conselho)' : '<span class="form-hint">Dica: crie o projeto com os manuais (aba “Como revisar no Claude”).</span>'}</li>
      <li>Cole o pedido (Ctrl+V)${anexos.length && !a.body ? ', anexe o arquivo' : ''} e envie. Quando o Claude responder, copie a resposta.</li>
      <li><button type="button" class="btn btn-secondary btn-sm" data-cs="paste">Colar resposta do Claude</button></li>`;
    B().openModal('modal-cs-claude');
  }

  async function iaReview() {
    const a = S.ata;
    if (!a || S.iaBusy) return;
    if (!a.body && !a.files.some(f => /^(application\/pdf|image\/)/.test(f.mime))) { B().showToast('Anexe o arquivo da ata (PDF ou foto) ou cole o texto primeiro.', 'error'); return; }
    S.iaBusy = true; render();
    const id = a.id;
    try {
      let j = null, r;
      try {
        r = await fetch('api/revisar-ata', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ token: B().token(), id, prompt: claudePrompt(a, true) }) });
        j = await r.json();
      } catch (e) { throw new Error('Sem conexão com a IA. Verifique a internet e tente de novo.'); }
      if (!j || !j.ok) throw Object.assign(new Error((j && j.error) || 'A IA não respondeu.'), { code: j && j.code });
      const review = parseClaude(j.text);
      const s = await call('reviewSave', { id, review, model: j.model }, `Análise pronta: ${review.ajustes.length} ajuste${review.ajustes.length === 1 ? '' : 's'}.`);
      if (s && s.ata && S.openId === id) S.ata = s.ata;
    } catch (e) {
      if (e.code === 'AUTH') B().handleApiError(e); else B().showToast(e.message, 'error');
    } finally { S.iaBusy = false; render(); }
  }

  async function savePaste() {
    let review;
    try { review = parseClaude($('cs-paste-text').value); } catch (e) { B().showToast(e.message, 'error'); return; }
    const btn = $('btn-cs-paste-save');
    btn.disabled = true;
    try {
      const r = await call('reviewSave', { id: S.openId, review }, `Revisão gravada: ${review.ajustes.length} ajuste${review.ajustes.length === 1 ? '' : 's'}.`);
      if (r) { B().closeModal($('modal-cs-paste')); render(); }
    } finally { btn.disabled = false; }
  }

  async function startAuto() {
    const r = await fetch(B().supabaseUrl + '/functions/v1/conselho-atas', {
      method: 'POST', headers: { 'Content-Type': 'application/json', apikey: B().supabaseKey },
      body: JSON.stringify({ op: 'iniciar', token: B().token(), id: S.openId })
    }).then(x => x.json()).catch(() => ({ ok: false, error: 'Sem conexão com a revisão automática.' }));
    if (!r.ok) { B().showToast(r.error || 'Falha ao iniciar a revisão.', 'error'); return; }
    S.ata = r.ata; B().showToast('Revisão automática iniciada. Fica pronta em alguns minutos.'); render();
  }

  // ---------------------------------------------------------------------------
  // Eventos
  // ---------------------------------------------------------------------------
  document.addEventListener('click', async (e) => {
    const el = e.target.closest('[data-cs]');
    if (!el) return;
    const id = el.dataset.id, act = el.dataset.cs;
    switch (act) {
      case 'tab': S.tab = id; render(); break;
      case 'reload': S.error = null; load(true); break;
      case 'open': openAta(id); break;
      case 'back': S.openId = null; S.ata = null; render(); window.scrollTo(0, 0); break;
      case 'edit': openAtaModal(S.ata); break;
      case 'delete':
        if (!await B().confirmDialog(`Excluir a ${ataTitle(S.ata)} com os arquivos e a revisão? Não dá para desfazer.`, { title: 'Excluir ata', okLabel: 'Excluir', danger: true })) return;
        if (await call('deleteAta', { id: S.openId }, 'Ata excluída.')) { S.openId = null; S.ata = null; render(); }
        break;
      case 'file': openFile(id); break;
      case 'del-file':
        if (!await B().confirmDialog('Excluir este arquivo da ata?', { title: 'Excluir arquivo', okLabel: 'Excluir', danger: true })) return;
        if (await call('deleteFile', { id }, 'Arquivo excluído.')) render();
        break;
      case 'del-ref':
        if (!await B().confirmDialog('Excluir este documento de referência?', { title: 'Excluir documento', okLabel: 'Excluir', danger: true })) return;
        if (await call('deleteRef', { id }, 'Documento excluído.')) render();
        break;
      case 'claude': openClaude(); break;
      case 'copy-prompt': if (S.ata && await copyText(claudePrompt(S.ata))) B().showToast('Pedido copiado.'); break;
      case 'copy-instructions': if (await copyText(projectInstructions())) B().showToast('Instruções copiadas. Cole em “Instruções” do projeto no Claude.'); break;
      case 'paste': B().closeModal($('modal-cs-claude')); $('cs-paste-text').value = ''; B().openModal('modal-cs-paste', $('cs-paste-text')); break;
      case 'auto': startAuto(); break;
      case 'ia': iaReview(); break;
      case 'doc-new': openDocModal(null); break;
      case 'doc-dir': S.docDir = id; S.docStatus = ''; render(); break;
      case 'doc-open': openDocModal(S.docs.find(d => d.id === id) || null); break;
      case 'doc-del-file':
        if (!await B().confirmDialog('Excluir este arquivo do documento?', { title: 'Excluir arquivo', okLabel: 'Excluir', danger: true })) return;
        if (await call('deleteDocFile', { id }, 'Arquivo excluído.')) { renderDocFiles(); render(); }
        break;
    }
  });
  document.addEventListener('change', async (e) => {
    const el = e.target.closest('[data-cs-change]');
    if (!el) return;
    const act = el.dataset.csChange;
    if (act === 'done') {
      const r = await call('markDone', { id: S.openId, item: el.dataset.id, done: el.checked });
      if (r) render();
    } else if (act === 'attach') {
      const files = Array.from(el.files || []); el.value = '';
      for (const f of files) {
        try {
          B().showToast(`Enviando “${f.name}”…`);
          const p = await prepareFile(f);
          const r = await call('uploadFile', { ataId: S.openId, name: p.name, mime: p.mime, data: p.data }, 'Arquivo anexado.');
          if (r && p.text && p.text.length > 80 && !S.ata.body) {
            const a = S.ata;
            await call('upsertAta', { ...a, body: p.text }, 'Texto da ata copiado do arquivo para a conferência automática.');
          }
        } catch (err) { B().showToast(err.message, 'error'); }
      }
      render();
    } else if (act === 'ref-file') {
      const f = el.files && el.files[0]; el.value = '';
      if (!f) return;
      try {
        const p = await prepareFile(f);
        await call('uploadRef', { name: f.name.replace(/\.[^.]+$/, ''), mime: p.mime, data: p.data }, 'Documento adicionado.');
        render();
      } catch (err) { B().showToast(err.message, 'error'); }
    }
  });
  document.addEventListener('DOMContentLoaded', buildModals);
  // novo ata pelo botão do topo
  document.addEventListener('click', (e) => {
    if (e.target.closest('#btn-cs-new')) openAtaModal(null);
    if (e.target.closest('#btn-cs-import')) openImport();
  });

  window.IPFConselho = { render, reset: () => { S.user = null; }, _autoCheck: autoCheck, _parse: parseClaude, _prompt: claudePrompt, _parseName: parseAtaName };
})();
