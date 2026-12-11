// Função "conselho-atas" (Supabase Edge Function)
// Revisa a ata de uma reunião do Conselho com base no Regulamento para Confecção de Atas
// dos Concílios da IPB e no Manual Presbiteriano (CI/IPB e PL/IPB), e devolve os ajustes
// necessários, cada um com o fundamento (artigo, parágrafo, inciso e página do Manual).
//
// A revisão roda pela API de lotes (Message Batches) da Anthropic: não depende do limite
// de tempo da Edge Function e custa a metade. O site pede "iniciar" e depois "verificar"
// de tempos em tempos; quando o lote termina, o resultado é gravado na ata.
//
// Segredo necessário (Supabase → Edge Functions → Secrets): ANTHROPIC_API_KEY
// Opcional: ANTHROPIC_MODEL. Publicar com verify_jwt desligado: a função confere a sessão
// do sistema pela ipf_conselho (só o Secretário do Conselho e o pastor iniciam a revisão).
// O texto dos manuais NÃO fica no código: vem da tabela ipf_council_refs (marcados "ai").
import Anthropic from "npm:@anthropic-ai/sdk";
import { strFromU8, unzipSync } from "npm:fflate@0.8.2";

const MODEL = Deno.env.get("ANTHROPIC_MODEL") || "claude-opus-5-5";
const FALLBACK_MODEL = "claude-opus-4-8"; // se o modelo principal recusar, o lote é refeito neste
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON = Deno.env.get("SUPABASE_ANON_KEY")!;

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

async function conselho(action: string, token: unknown, payload: Record<string, unknown>) {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/ipf_conselho`, {
    method: "POST",
    headers: { "Content-Type": "application/json", apikey: ANON, Authorization: `Bearer ${ANON}` },
    body: JSON.stringify({ req: { action, token, payload } }),
  });
  const j = await r.json().catch(() => null);
  if (!r.ok || !j) throw new Error("Falha ao consultar o banco.");
  if (!j.ok) throw Object.assign(new Error(j.error || "Erro no banco."), { code: j.code });
  return j;
}

// Itens que o Regulamento de Atas e a CI/IPB pedem numa ata de Conselho.
// "aplica": todas | digital | manuscrito | livro (capa, termos: só dá para ver no livro inteiro)
const REGRAS: { id: string; grupo: string; ref: string; aplica: string; texto: string }[] = [
  { id: "c01", grupo: "Conteúdo", ref: "Regulamento de Atas, art. 10, § 1º", aplica: "todas", texto: "Número da ata, hora, data e local da reunião (em reunião on-line ou mista, o endereço da sede e o link da plataforma)." },
  { id: "c02", grupo: "Conteúdo", ref: "Regulamento de Atas, art. 10, § 2º", aplica: "todas", texto: "Membros presentes e ausentes; quem presidiu e quem fez a oração inicial." },
  { id: "c03", grupo: "Conteúdo", ref: "Regulamento de Atas, art. 10, § 3º", aplica: "todas", texto: "Nomes completos na primeira vez em que aparecem." },
  { id: "c04", grupo: "Conteúdo", ref: "Regulamento de Atas, art. 10, § 4º", aplica: "todas", texto: "Valores em dinheiro também por extenso." },
  { id: "c05", grupo: "Conteúdo", ref: "Regulamento de Atas, art. 10, § 6º", aplica: "todas", texto: "Leitura e aprovação da ata anterior (ou o adiamento, com o motivo)." },
  { id: "c06", grupo: "Conteúdo", ref: "Regulamento de Atas, art. 10, § 7º", aplica: "todas", texto: "Registra as resoluções tomadas, sem relatar sugestões ou propostas não aprovadas." },
  { id: "c07", grupo: "Conteúdo", ref: "Regulamento de Atas, art. 10, § 8º", aplica: "todas", texto: "Encerramento com a hora e o nome de quem fez a oração final." },
  { id: "c08", grupo: "Conteúdo", ref: "Regulamento de Atas, art. 10, § 9º", aplica: "todas", texto: "Termina com o nome de quem a redigiu e lavrou e as assinaturas (secretário e presidente)." },
  { id: "c09", grupo: "Conteúdo", ref: "Regulamento de Atas, art. 16", aplica: "todas", texto: "Se o presidente secretariou, assina como Presidente-Secretário (ou Presidente e Secretário ad hoc)." },
  { id: "c10", grupo: "Conteúdo", ref: "Regulamento de Atas, art. 18", aplica: "todas", texto: "Texto dividido em itens (por exemplo, assuntos internos e externos)." },
  { id: "c11", grupo: "Conteúdo", ref: "CI/IPB, art. 76", aplica: "todas", texto: "Quórum: o pastor e um terço dos presbíteros, nunca menos de dois (em urgência, pastor e um presbítero, ad referendum)." },
  { id: "k01", grupo: "Atos do Conselho", ref: "Regulamento de Atas, art. 12, § 1º", aplica: "todas", texto: "Profissão de fé: nome do candidato, exame sobre fé, conhecimento do Evangelho e prática da vida cristã, e se foi aceito." },
  { id: "k02", grupo: "Atos do Conselho", ref: "Regulamento de Atas, art. 12, § 2º, I", aplica: "todas", texto: "Relatório dos atos pastorais com as celebrações da Santa Ceia (datas, locais e celebrantes)." },
  { id: "k03", grupo: "Atos do Conselho", ref: "Regulamento de Atas, art. 12, § 2º, II", aplica: "todas", texto: "Admissão de comungantes com os dados exigidos (nascimento, sexo, procedência, estado civil, profissão, endereço, modo de recepção e celebrante)." },
  { id: "k04", grupo: "Atos do Conselho", ref: "Regulamento de Atas, art. 12, § 2º, III", aplica: "todas", texto: "Batismo e arrolamento de não comungantes (nome, nascimento, sexo, pais, celebrante, data e local)." },
  { id: "k05", grupo: "Atos do Conselho", ref: "Regulamento de Atas, art. 12, § 2º, IV", aplica: "todas", texto: "Falecimentos, casamentos (com o número do registro) e transferências e outras mudanças no rol." },
  { id: "k06", grupo: "Atos do Conselho", ref: "Regulamento de Atas, art. 12, § 3º", aplica: "todas", texto: "Transcrição da ata da Assembleia que elegeu oficiais ou pastor, quando houve eleição." },
  { id: "k07", grupo: "Atos do Conselho", ref: "Regulamento de Atas, art. 12, § 4º", aplica: "todas", texto: "Assuntos disciplinares não ficam nesta ata: vão para ata e livro próprios." },
  { id: "k08", grupo: "Atos do Conselho", ref: "Regulamento de Atas, art. 17", aplica: "todas", texto: "Na última ata antes da reunião ordinária do Presbitério, a estatística do movimento espiritual e financeiro do ano." },
  { id: "f01", grupo: "Forma", ref: "Regulamento de Atas, art. 13", aplica: "todas", texto: "Sem entrelinhas, emendas ou rasuras." },
  { id: "f02", grupo: "Forma", ref: "Regulamento de Atas, art. 15", aplica: "todas", texto: "Correções só por auto de correção, emenda ou acréscimo lavrado em seguida." },
  { id: "f03", grupo: "Forma", ref: "Regulamento de Atas, art. 14", aplica: "todas", texto: "Só abreviações consagradas (Rev., Presb., Diác., CI/IPB etc.)." },
  { id: "f04", grupo: "Forma", ref: "Regulamento de Atas, art. 20", aplica: "todas", texto: "Páginas numeradas em sequência, no canto superior ou inferior direito." },
  { id: "f05", grupo: "Forma", ref: "Regulamento de Atas, art. 2º, § 2º e § 3º", aplica: "todas", texto: "Folhas rubricadas pelo presidente e pelo secretário que exerceram as funções." },
  { id: "m01", grupo: "Livro manuscrito", ref: "Regulamento de Atas, art. 5º", aplica: "manuscrito", texto: "Margens de 3 cm com os assuntos na margem externa; tinta preta ou azul; texto justificado em uma coluna; ata começa na primeira linha e as linhas que sobram são inutilizadas." },
  { id: "d01", grupo: "Livro digital", ref: "Regulamento de Atas, art. 6º", aplica: "digital", texto: "Folha Carta, A4 ou Ofício, margens de 3 cm, retrato, impressa de um lado; fonte legível de 12 a 14 pontos; destaques só em títulos, ênfases e citações." },
  { id: "d02", grupo: "Livro digital", ref: "Regulamento de Atas, art. 6º, § 8º", aplica: "digital", texto: "Parágrafo único, sem recuo, em uma coluna, começando na primeira linha da página; linhas que sobram preenchidas com hífens." },
  { id: "d03", grupo: "Livro digital", ref: "Regulamento de Atas, art. 6º, § 9º; art. 7º", aplica: "digital", texto: "Notas de rodapé numeradas com: nº da ata, data e hora de início; presentes e ausentes; leitura e aprovação da ata; assuntos; data e hora do término." },
  { id: "l01", grupo: "Livro de atas", ref: "Regulamento de Atas, arts. 2º, 3º e 8º", aplica: "livro", texto: "Capa, termo de abertura, número de folhas e encadernação do livro." },
];

const SISTEMA = `Você ajuda o Secretário do Conselho de uma Igreja Presbiteriana do Brasil (IPB) a revisar a ata de uma reunião do Conselho antes de lavrá-la no livro ou antes de enviá-la ao exame do Presbitério.
Você recebe os documentos de referência (trechos do Manual Presbiteriano, edição 2025: Constituição da IPB (CI/IPB), Princípios de Liturgia (PL/IPB) e o Regulamento para Confecção de Atas dos Concílios da IPB), os dados da reunião, a ata (texto digitado, PDF, Word convertido em texto ou fotos) e uma lista de verificações.

Tarefa:
1. Leia a ata inteira com atenção.
2. Aponte em "ajustes" cada correção necessária ou recomendada, de forma prática, como faria um secretário experiente. Para cada ajuste:
   - "onde": localize na ata (página do arquivo, item ou parágrafo) e cite um trecho curto, entre aspas, quando houver.
   - "problema": o que está errado ou faltando, em uma ou duas frases.
   - "ajuste": o que fazer; sempre que possível, dê a redação sugerida pronta para copiar.
   - "gravidade": "obrigatorio" (descumpre o Regulamento ou a CI/IPB), "recomendado" (boa prática ou clareza) ou "sugestao" (estilo, ortografia, padronização).
   - "fundamento": documento (use "Regulamento de Atas", "CI/IPB" ou "PL/IPB"), artigo, parágrafo (ex.: "§ 2º" ou "parágrafo único"), inciso (algarismo romano), alínea, e "pagina" com a página do Manual Presbiteriano 2025 em que o dispositivo está. Nos textos de referência a página aparece no cabeçalho de cada página impressa (por exemplo, "550 MANUAL PRESBITERIANO" ou "CONSTITUIÇÃO 87"). Use só dispositivos que existem nos textos enviados; nunca invente artigo, parágrafo ou página: deixe vazio o que não tiver certeza. Para ajustes de português ou estilo sem base normativa, deixe o fundamento vazio.
3. Em "verificacoes", responda um item para cada verificação da lista (pelo "regraId"): "conforme" (a ata mostra que foi cumprida), "nao_conforme", "nao_verificavel" (o material não permite concluir, por exemplo formatação de um texto colado, rubricas ou o livro inteiro) ou "nao_se_aplica" (por exemplo, não houve profissão de fé nesta reunião). Não marque "conforme" sem evidência; em "observacao" diga em poucas palavras o que viu.
4. Em "resumo", escreva de 1 a 3 parágrafos curtos com a avaliação geral e os pontos principais. Em "parecer": "sem_ajustes", "ajustes_leves" (só recomendações e sugestões) ou "ajustes_necessarios" (há pelo menos um ajuste obrigatório).
5. Assuntos disciplinares, se aparecerem, devem ser apontados como ajuste obrigatório (vão para livro próprio), sem repetir detalhes pessoais no seu texto.
Escreva em português do Brasil, em tom respeitoso e objetivo. Não invente fatos, nomes ou números que não estejam na ata. Ordene os ajustes pela ordem em que aparecem na ata.`;

const FUNDAMENTO = {
  type: "object",
  properties: {
    documento: { type: "string" }, artigo: { type: "string" }, paragrafo: { type: "string" },
    inciso: { type: "string" }, alinea: { type: "string" }, pagina: { type: "string" },
  },
  required: ["documento", "artigo", "paragrafo", "inciso", "alinea", "pagina"],
  additionalProperties: false,
};
const SCHEMA = {
  type: "object",
  properties: {
    parecer: { type: "string", enum: ["sem_ajustes", "ajustes_leves", "ajustes_necessarios"] },
    resumo: { type: "string" },
    ajustes: {
      type: "array",
      items: {
        type: "object",
        properties: {
          gravidade: { type: "string", enum: ["obrigatorio", "recomendado", "sugestao"] },
          onde: { type: "string" }, problema: { type: "string" }, ajuste: { type: "string" },
          fundamento: FUNDAMENTO,
        },
        required: ["gravidade", "onde", "problema", "ajuste", "fundamento"],
        additionalProperties: false,
      },
    },
    verificacoes: {
      type: "array",
      items: {
        type: "object",
        properties: {
          regraId: { type: "string" },
          situacao: { type: "string", enum: ["conforme", "nao_conforme", "nao_verificavel", "nao_se_aplica"] },
          observacao: { type: "string" },
        },
        required: ["regraId", "situacao", "observacao"],
        additionalProperties: false,
      },
    },
  },
  required: ["parecer", "resumo", "ajustes", "verificacoes"],
  additionalProperties: false,
};

// texto de um .docx (Word): parágrafos de word/document.xml
function docxText(b64: string): string {
  const bin = Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
  const files = unzipSync(bin, { filter: (f) => f.name === "word/document.xml" });
  const xml = files["word/document.xml"] ? strFromU8(files["word/document.xml"]) : "";
  return xml
    .replace(/<w:tab\/>/g, "\t").replace(/<w:br[^>]*\/>/g, "\n").replace(/<\/w:p>/g, "\n")
    .replace(/<[^>]+>/g, "")
    .replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"').replace(/&apos;/g, "'").replace(/&amp;/g, "&")
    .replace(/\n{3,}/g, "\n\n").trim();
}
const fromB64Text = (b64: string) => new TextDecoder().decode(Uint8Array.from(atob(b64), (c) => c.charCodeAt(0)));

type Fonte = {
  ata: Record<string, string>;
  files: { name: string; mime: string; data: string }[];
  refs: { name: string; mime: string; text?: string; data?: string }[];
};

function montarPedido(src: Fonte, model: string) {
  const ata = src.ata;
  const content: unknown[] = [];
  // 1) referências (iguais em toda revisão: ficam em cache)
  src.refs.forEach((r) => {
    if (r.text) content.push({ type: "document", source: { type: "text", media_type: "text/plain", data: r.text }, title: r.name });
    else if (r.mime === "application/pdf" && r.data) content.push({ type: "document", source: { type: "base64", media_type: "application/pdf", data: r.data }, title: r.name });
    else if (r.data && r.mime.includes("wordprocessingml")) content.push({ type: "document", source: { type: "text", media_type: "text/plain", data: docxText(r.data) }, title: r.name });
  });
  if (content.length) (content[content.length - 1] as Record<string, unknown>).cache_control = { type: "ephemeral" };
  // 2) a ata
  const dados = {
    numero: ata.number, data: ata.date, hora: ata.time, tipo: ata.kind === "extraordinaria" ? "extraordinária" : "ordinária",
    livro: ata.book, folhas: ata.pages, formato_do_livro: ata.format, presidente: ata.president, secretario: ata.secretary,
    observacoes_do_secretario: ata.notes,
  };
  content.push({ type: "text", text: "Dados da reunião informados no sistema: " + JSON.stringify(dados) });
  let temAta = false;
  if ((ata.body || "").trim()) {
    content.push({ type: "text", text: "TEXTO DA ATA (digitado ou colado no sistema; a formatação original não aparece):\n\n" + ata.body });
    temAta = true;
  }
  src.files.forEach((f, i) => {
    const nome = `Arquivo ${i + 1}: ${f.name}`;
    if (f.mime === "application/pdf") {
      content.push({ type: "document", source: { type: "base64", media_type: "application/pdf", data: f.data }, title: nome });
    } else if (f.mime.includes("wordprocessingml")) {
      content.push({ type: "text", text: `${nome} (Word convertido em texto; a formatação original não aparece):\n\n` + docxText(f.data) });
    } else if (f.mime === "text/plain") {
      content.push({ type: "text", text: `${nome}:\n\n` + fromB64Text(f.data) });
    } else if (/^image\/(jpeg|png|webp)$/.test(f.mime)) {
      content.push({ type: "text", text: nome + " (foto de página):" });
      content.push({ type: "image", source: { type: "base64", media_type: f.mime, data: f.data } });
    } else return;
    temAta = true;
  });
  if (!temAta) throw new Error("A ata não tem texto nem arquivo anexado para a IA revisar.");
  const regras = REGRAS.filter((g) => g.aplica === "todas" || g.aplica === "livro" || g.aplica === (ata.format || "digital"));
  content.push({
    type: "text",
    text: "Verificações (responda uma para cada regraId):\n" + regras.map((g) => `- ${g.id} [${g.ref}]: ${g.texto}`).join("\n") +
      "\n\nRevise a ata e devolva o resultado no formato pedido.",
  });
  return {
    model,
    max_tokens: 32000,
    thinking: { type: "adaptive" },
    output_config: { effort: "high", format: { type: "json_schema", schema: SCHEMA } },
    system: SISTEMA,
    messages: [{ role: "user", content }],
  };
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (request.method !== "POST") return json({ ok: false, error: "Use POST." }, 405);
  let body: Record<string, unknown> = {};
  try { body = await request.json(); } catch { return json({ ok: false, error: "Pedido inválido." }, 400); }
  const { token, id, op } = body as { token?: string; id?: string; op?: string };
  try {
    const apiKey = Deno.env.get("ANTHROPIC_API_KEY");
    if (!apiKey) return json({ ok: false, error: "A IA ainda não foi ligada: falta a chave ANTHROPIC_API_KEY no Supabase (Edge Functions → Secrets)." });
    const client = new Anthropic({ apiKey });

    if (op === "iniciar") {
      const src = await conselho("reviewSource", token, { id }) as Fonte & { ata: Record<string, string> };
      if (src.ata.reviewState === "analisando" && src.ata.reviewBatch) return json({ ok: true, ata: src.ata });
      const params = montarPedido(src, MODEL);
      const batch = await client.messages.batches.create({ requests: [{ custom_id: String(id), params: params as never }] });
      const r = await conselho("reviewSet", token, { id, state: "analisando", batch: batch.id, model: MODEL });
      return json({ ok: true, ata: r.ata });
    }

    if (op === "verificar") {
      const { ata } = await conselho("getAta", token, { id });
      if (ata.reviewState !== "analisando" || !ata.reviewBatch) return json({ ok: true, ata });
      const batch = await client.messages.batches.retrieve(ata.reviewBatch);
      if (batch.processing_status !== "ended") return json({ ok: true, ata, andamento: batch.processing_status });
      const fim = async (state: "pronta" | "erro", extra: Record<string, unknown>) =>
        json({ ok: true, ata: (await conselho("reviewSet", token, { id, state, batch: ata.reviewBatch, ...extra })).ata });
      for await (const res of await client.messages.batches.results(ata.reviewBatch)) {
        if (res.result.type !== "succeeded") {
          const motivo = res.result.type === "errored"
            ? "A IA não conseguiu concluir a revisão (" + (res.result.error?.error?.message || "erro do serviço") + "). Tente de novo."
            : "A revisão expirou ou foi cancelada. Tente de novo.";
          return await fim("erro", { error: motivo });
        }
        const msg = res.result.message;
        if (msg.stop_reason === "refusal") {
          // o modelo principal recusou: refaz uma vez com outro modelo (lotes não aceitam o parâmetro fallbacks)
          if (msg.model !== FALLBACK_MODEL && ata.reviewModel !== FALLBACK_MODEL) {
            const src = await conselho("reviewSource", token, { id }) as Fonte;
            const novo = await client.messages.batches.create({ requests: [{ custom_id: String(id), params: montarPedido(src, FALLBACK_MODEL) as never }] });
            const r = await conselho("reviewSet", token, { id, state: "analisando", batch: novo.id, model: FALLBACK_MODEL });
            return json({ ok: true, ata: r.ata });
          }
          return await fim("erro", { error: "A IA não aceitou revisar este material. Confira o arquivo e tente de novo." });
        }
        if (msg.stop_reason === "max_tokens") return await fim("erro", { error: "A ata é longa demais para uma revisão só. Divida o arquivo e tente de novo." });
        const texto = msg.content.filter((b) => b.type === "text").map((b) => (b as { text: string }).text).join("");
        let review;
        try { review = JSON.parse(texto); } catch { return await fim("erro", { error: "A resposta da IA veio incompleta. Tente de novo." }); }
        (review.ajustes || []).forEach((a: Record<string, unknown>, i: number) => { a.id = "a" + (i + 1); });
        review.regras = REGRAS.map(({ id, grupo, ref, texto }) => ({ id, grupo, ref, texto }));
        review.uso = { entrada: msg.usage.input_tokens + (msg.usage.cache_read_input_tokens || 0) + (msg.usage.cache_creation_input_tokens || 0), saida: msg.usage.output_tokens };
        return await fim("pronta", { review, model: msg.model });
      }
      return await fim("erro", { error: "A revisão terminou sem resultado. Tente de novo." });
    }
    return json({ ok: false, error: "Operação desconhecida." }, 400);
  } catch (e) {
    const err = e as Error & { code?: string; status?: number };
    if (err.code) return json({ ok: false, error: err.message, code: err.code });
    if (err.status === 401) return json({ ok: false, error: "A chave da IA (ANTHROPIC_API_KEY) não foi aceita. Confira a chave no Supabase." });
    if (err.status === 400 && /credit|billing/i.test(err.message)) return json({ ok: false, error: "A conta da IA está sem crédito. Adicione crédito em console.anthropic.com." });
    return json({ ok: false, error: "Falha na revisão: " + (err.message || String(e)) });
  }
});
