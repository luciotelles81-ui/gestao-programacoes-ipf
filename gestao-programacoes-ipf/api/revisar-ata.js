// Revisão de ata pela IA, direto no sistema (área do Conselho).
// Roda como função da Vercel e usa o AI Gateway da Vercel (crédito mensal gratuito da conta).
// Fluxo: confere no banco (ipf_conselho/reviewSource) se quem pediu é Secretário do Conselho ou gestor,
// pega o arquivo da ata, manda para o Claude e devolve o texto da resposta. O navegador lê o JSON
// e grava a revisão na ata (ação reviewSave), como já faz com a resposta colada do claude.ai.
const SUPABASE_URL = process.env.SUPABASE_URL || 'https://vocwzltpsrobahemhdic.supabase.co';
const SUPABASE_KEY = process.env.SUPABASE_KEY || 'sb_publishable_yTAx09CDvPFhssxpH-o2hg__n1rBnkt';
// Tenta do melhor para o mais simples: o crédito gratuito da Vercel não libera todos os modelos.
const MODELS = (process.env.CONSELHO_IA_MODEL ? [process.env.CONSELHO_IA_MODEL] : [])
  .concat(['anthropic/claude-sonnet-5.5', 'anthropic/claude-sonnet-5', 'anthropic/claude-haiku-5.5', 'anthropic/claude-haiku-4.5']);
const MODEL_NAMES = { 'anthropic/claude-sonnet-5.5': 'Claude Sonnet 5.5', 'anthropic/claude-sonnet-5': 'Claude Sonnet 5', 'anthropic/claude-haiku-5.5': 'Claude Haiku 5.5', 'anthropic/claude-haiku-4.5': 'Claude Haiku 4.5' };
const GW = 'https://ai-gateway.vercel.sh/v1';
const PREFER = ['google/', 'openai/', 'alibaba/', 'deepseek/', 'mistral/', 'moonshotai/', 'zai/', 'meta/', 'xai/', 'amazon/'];

// Quando a Vercel não libera o Claude no plano gratuito, pergunta quais modelos de texto estão liberados
// e devolve os melhores candidatos (os que leem PDF/imagem primeiro, se a ata for escaneada).
async function freeModels(key, needFile, tried) {
  try {
    const r = await fetch(GW + '/models?include_availability', { headers: { Authorization: 'Bearer ' + key } });
    const j = await r.json().catch(() => null);
    const list = (j && j.data) || [];
    const ok = list.filter(m => m && m.id && !tried.includes(m.id)
      && (!m.type || m.type === 'language')
      && (!m.model_eligibility || m.model_eligibility.status === 'eligible')
      && !/tts|transcribe|stt|embed|image|video|rerank|guard|toolcall/i.test(m.id));
    const reads = m => { const t = (m.tags || []).join(' ') + ' ' + JSON.stringify(m.architecture || {}); return /file|vision|image/.test(t); };
    const rank = m => { const i = PREFER.findIndex(p => m.id.startsWith(p)); return (needFile && !reads(m) ? 100 : 0) + (i < 0 ? 50 : i); };
    console.error('[revisar-ata] liberados', ok.map(m => m.id).join(', ').slice(0, 800));
    return ok.sort((a, b) => rank(a) - rank(b)).slice(0, 5).map(m => m.id);
  } catch (e) { console.error('[revisar-ata] lista de modelos', e.message); return []; }
}

const MAX_FILE_B64 = 14 * 1024 * 1024; // soma dos anexos enviados à IA

async function rpc(action, token, payload) {
  const headers = { 'Content-Type': 'application/json', apikey: SUPABASE_KEY };
  if (/^eyJ/.test(SUPABASE_KEY)) headers.Authorization = 'Bearer ' + SUPABASE_KEY;
  const r = await fetch(SUPABASE_URL + '/rest/v1/rpc/ipf_conselho', {
    method: 'POST', headers, body: JSON.stringify({ req: { action, token, payload } })
  });
  const j = await r.json().catch(() => null);
  if (!r.ok || !j) throw Object.assign(new Error('Banco de dados indisponível (' + r.status + ').'), { status: 502 });
  if (!j.ok) throw Object.assign(new Error(j.error || 'Sem permissão.'), { status: j.code === 'AUTH' ? 401 : 403, code: j.code });
  return j;
}

function readBody(req) {
  if (req.body && typeof req.body === 'object') return Promise.resolve(req.body);
  return new Promise((resolve, reject) => {
    let s = '';
    req.on('data', (c) => { s += c; if (s.length > 2e6) reject(new Error('Pedido grande demais.')); });
    req.on('end', () => { try { resolve(JSON.parse(s || '{}')); } catch (e) { reject(e); } });
    req.on('error', reject);
  });
}

module.exports = async function handler(req, res) {
  const send = (status, obj) => { res.statusCode = status; res.setHeader('Content-Type', 'application/json; charset=utf-8'); res.end(JSON.stringify(obj)); };
  if (req.method !== 'POST') return send(405, { ok: false, error: 'Use POST.' });
  try {
    const body = await readBody(req);
    const token = String(body.token || ''), id = String(body.id || ''), prompt = String(body.prompt || '');
    if (!token || !id || prompt.length < 50 || prompt.length > 400000) return send(400, { ok: false, error: 'Pedido incompleto.' });

    const src = await rpc('reviewSource', token, { id }); // também confere a permissão
    const ata = src.ata || {};
    const content = [];
    let total = 0;
    // anexa o original quando a ata não tem texto (PDF digitalizado ou foto)
    if (!ata.body) {
      for (const f of src.files || []) {
        if (total + f.data.length > MAX_FILE_B64) break;
        if (f.mime === 'application/pdf') content.push({ type: 'document', source: { type: 'base64', media_type: 'application/pdf', data: f.data }, title: f.name });
        else if (/^image\/(jpeg|png|webp)$/.test(f.mime)) content.push({ type: 'image', source: { type: 'base64', media_type: f.mime, data: f.data } });
        else continue;
        total += f.data.length;
      }
      if (!content.length) return send(400, { ok: false, error: 'Esta ata não tem texto nem PDF/foto para a IA ler. Anexe o arquivo da ata.' });
    }
    content.push({ type: 'text', text: prompt });

    const key = process.env.AI_GATEWAY_API_KEY || req.headers['x-vercel-oidc-token'] || process.env.VERCEL_OIDC_TOKEN;
    if (!key) return send(500, { ok: false, error: 'A IA ainda não está ligada neste site (AI Gateway da Vercel).' });
    const system = 'Você é um secretário de concílio experiente da Igreja Presbiteriana do Brasil e revisa atas do Conselho com base no Regulamento para Confecção de Atas e no Manual Presbiteriano. Responda em português do Brasil, somente com o JSON pedido.';
    let r, j, model;
    const queue = MODELS.slice(), tried = [];
    let discovered = false;
    while (queue.length) {
      model = queue.shift(); tried.push(model);
      r = await fetch(GW + '/messages', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + key, 'anthropic-version': '2023-06-01' },
        body: JSON.stringify({ model, max_tokens: /^anthropic\//.test(model) ? 12000 : 60000, system, messages: [{ role: 'user', content }] })
      });
      j = await r.json().catch(() => null);
      const m = String((j && j.error && (j.error.message || j.error)) || '');
      // modelo fora do plano gratuito ou indisponível: tenta o próximo
      if ((r.status === 403 && /free tier|access to this model/i.test(m)) || r.status === 404 || (discovered && queue.length && r.status >= 400 && r.status < 500)) {
        console.error('[revisar-ata] pulando', model, r.status, m.slice(0, 200));
        if (!queue.length && !discovered) { discovered = true; queue.push(...await freeModels(key, !ata.body, tried)); }
        continue;
      }
      // resposta cortada (modelos que "pensam" gastam parte do limite pensando): tenta o próximo
      if (r.ok && j && j.stop_reason === 'max_tokens') {
        console.error('[revisar-ata] cortada', model, JSON.stringify(j.usage || {}));
        if (!queue.length && !discovered) { discovered = true; queue.push(...await freeModels(key, !ata.body, tried)); }
        if (queue.length) continue;
      }
      break;
    }
    if (!r.ok || !j) {
      const msg = (j && j.error && (j.error.message || j.error)) || ('erro ' + r.status);
      console.error('[revisar-ata] AI Gateway', r.status, model, JSON.stringify(j || {}).slice(0, 1500));
      const detail = ' [' + r.status + ': ' + String(typeof msg === 'string' ? msg : JSON.stringify(msg)).slice(0, 300) + ']';
      const friendly = (/free tier|access to this model/i.test(String(msg))
        ? 'O plano gratuito da Vercel não liberou nenhum modelo que sirva (tentados: ' + tried.join(', ') + '). Use “Revisar no Claude” enquanto isso.'
        : r.status === 402 || /credit|balance|payment|insufficient/i.test(String(msg))
        ? 'A Vercel recusou o pedido por falta de crédito da IA. Use “Revisar no Claude” enquanto isso.'
        : 'A IA não respondeu agora. Tente de novo em instantes.') + detail;
      return send(502, { ok: false, error: friendly });
    }
    console.error('[revisar-ata] ok', model, j.stop_reason, JSON.stringify(j.usage || {}));
    const text = (j.content || []).filter(b => b.type === 'text').map(b => b.text).join('\n');
    if (j.stop_reason === 'max_tokens') return send(502, { ok: false, error: 'A resposta da IA ficou longa demais e foi cortada. Tente de novo.' });
    return send(200, { ok: true, text, model: (MODEL_NAMES[model] || model) + ' (IA do sistema)', usage: j.usage || null });
  } catch (e) {
    return send(e.status || 500, { ok: false, error: e.message || 'Falha na revisão.', code: e.code });
  }
};
