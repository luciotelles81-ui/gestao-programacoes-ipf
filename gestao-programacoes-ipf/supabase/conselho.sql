-- =============================================================================
-- Área do Conselho · atas das reuniões e revisão por IA
--
-- Rodar DEPOIS do schema.sql (usa ipf_auth, ipf_access, ipf_log_add...).
-- Pode ser rodado de novo sem perder dados.
--
-- Quem acessa (módulo "documentos" de ipf_access):
--   gestor (pastor) e Secretário do Conselho: anexam, editam e pedem revisão da IA
--   Conselho (presbíteros): consultam
--   demais logins: não veem nada
-- O site chama POST /rest/v1/rpc/ipf_conselho { "req": { "action", "token", "payload" } }.
-- A revisão da IA é feita pela Edge Function "conselho-atas", que usa as mesmas
-- ações com a sessão de quem pediu (não precisa de chave secreta do banco).
-- =============================================================================

create table if not exists public.ipf_atas (
  id            text primary key,
  number        text not null default '',          -- número da ata no livro
  meeting_date  text not null,                     -- AAAA-MM-DD
  meeting_time  text not null default '',
  kind          text not null default 'ordinaria' check (kind in ('ordinaria','extraordinaria')),
  format        text not null default 'digital' check (format in ('digital','manuscrito')),
  book          text not null default '',          -- número do livro
  pages         text not null default '',          -- folhas
  president     text not null default '',
  secretary     text not null default '',
  status        text not null default 'rascunho' check (status in ('rascunho','aprovada')),
  body          text not null default '',          -- texto da ata (digitado ou colado)
  notes         text not null default '',
  review        jsonb,                             -- resultado da IA
  review_state  text not null default '' check (review_state in ('','analisando','pronta','erro')),
  review_batch  text not null default '',
  review_error  text not null default '',
  review_model  text not null default '',
  review_at     timestamptz,
  review_by     text not null default '',
  review_done   text[] not null default '{}',      -- ajustes que o secretário marcou como feitos
  created_at    timestamptz not null default now(),
  created_by    text not null default '',
  updated_at    timestamptz not null default now(),
  updated_by    text not null default ''
);
create index if not exists ipf_atas_date_idx on public.ipf_atas (meeting_date);

create table if not exists public.ipf_ata_files (
  id         text primary key,
  ata_id     text not null references public.ipf_atas (id) on delete cascade,
  name       text not null default '',
  mime       text not null default '',
  size       int not null default 0,
  data       bytea not null,
  created_at timestamptz not null default now(),
  created_by text not null default ''
);
create index if not exists ipf_ata_files_ata_idx on public.ipf_ata_files (ata_id);

-- manuais e regulamentos de consulta; os marcados com "ai" vão junto para a IA em cada revisão
create table if not exists public.ipf_council_refs (
  id          text primary key,
  name        text not null,
  description text not null default '',
  mime        text not null default '',
  size        int not null default 0,
  data        bytea not null,
  ai          boolean not null default false,
  sort        int not null default 0,
  created_at  timestamptz not null default now(),
  created_by  text not null default ''
);

-- Documentos do Conselho: recebidos (cartas, ofícios, pedidos de transferência...) e emitidos (ofícios, cartas, certidões...)
create table if not exists public.ipf_council_docs (
  id          text primary key,
  direction   text not null default 'recebido',
  number      text not null default '',               -- nº do ofício/carta emitido
  received_on text not null,                         -- AAAA-MM-DD (data de recebimento ou de emissão)
  sender      text not null default '',               -- remetente (recebido) ou destinatário (emitido)
  kind        text not null default 'carta',
  subject     text not null default '',
  status      text not null default 'recebido',
  notes       text not null default '',
  ata_ref     text not null default '',               -- ata em que o Conselho tratou o documento
  created_at  timestamptz not null default now(),
  created_by  text not null default '',
  updated_at  timestamptz not null default now(),
  updated_by  text not null default ''
);
create index if not exists ipf_council_docs_date_idx on public.ipf_council_docs (received_on);
alter table public.ipf_council_docs add column if not exists direction text not null default 'recebido';
alter table public.ipf_council_docs add column if not exists number text not null default '';

create table if not exists public.ipf_council_doc_files (
  id         text primary key,
  doc_id     text not null references public.ipf_council_docs (id) on delete cascade,
  name       text not null default '',
  mime       text not null default '',
  size       int not null default 0,
  data       bytea not null,
  created_at timestamptz not null default now(),
  created_by text not null default ''
);
create index if not exists ipf_council_doc_files_doc_idx on public.ipf_council_doc_files (doc_id);

do $$
declare t text;
begin
  foreach t in array array['ipf_atas','ipf_ata_files','ipf_council_refs','ipf_council_docs','ipf_council_doc_files'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
  end loop;
end $$;

-- ----------------------------------------------------------------------------
-- JSON
-- ----------------------------------------------------------------------------
create or replace function public.ipf_ata_files_json(v_ata text) returns jsonb
language sql stable set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'name', f.name, 'mime', f.mime, 'size', f.size,
                  'createdAt', ipf_iso(f.created_at), 'createdBy', f.created_by) order by f.created_at, f.id), '[]'::jsonb)
  from ipf_ata_files f where f.ata_id = v_ata
$$;

-- full = inclui o texto da ata e o resultado completo da revisão
create or replace function public.ipf_ata_json(a public.ipf_atas, with_full boolean) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_object(
    'id', a.id, 'number', a.number, 'date', a.meeting_date, 'time', a.meeting_time, 'kind', a.kind, 'format', a.format,
    'book', a.book, 'pages', a.pages, 'president', a.president, 'secretary', a.secretary, 'status', a.status,
    'notes', a.notes, 'hasBody', length(a.body) > 0,
    'reviewState', a.review_state, 'reviewError', a.review_error, 'reviewModel', a.review_model,
    'reviewAt', ipf_iso(a.review_at), 'reviewBy', a.review_by, 'reviewDone', to_jsonb(a.review_done),
    'reviewVerdict', coalesce(a.review #>> '{parecer}', ''),
    'reviewCount', coalesce(jsonb_array_length(case when jsonb_typeof(a.review -> 'ajustes') = 'array' then a.review -> 'ajustes' end), 0),
    'files', ipf_ata_files_json(a.id),
    'updatedAt', ipf_iso(a.updated_at), 'updatedBy', a.updated_by)
  || case when with_full then jsonb_build_object('body', a.body, 'review', a.review, 'reviewBatch', a.review_batch) else '{}'::jsonb end
$$;

create or replace function public.ipf_council_doc_json(d public.ipf_council_docs) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_object('id', d.id, 'direction', d.direction, 'number', d.number, 'date', d.received_on, 'sender', d.sender, 'kind', d.kind, 'subject', d.subject,
    'status', d.status, 'notes', d.notes, 'ataRef', d.ata_ref,
    'files', coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'name', f.name, 'mime', f.mime, 'size', f.size)
                       order by f.created_at, f.id) from ipf_council_doc_files f where f.doc_id = d.id), '[]'::jsonb),
    'createdAt', ipf_iso(d.created_at), 'createdBy', d.created_by, 'updatedAt', ipf_iso(d.updated_at), 'updatedBy', d.updated_by)
$$;

create or replace function public.ipf_conselho_json(me public.ipf_users) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_object(
    'atas', coalesce((select jsonb_agg(ipf_ata_json(a, false) order by a.meeting_date desc, a.number desc, a.id) from ipf_atas a), '[]'::jsonb),
    'refs', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'name', r.name, 'description', r.description, 'mime', r.mime,
                       'size', r.size, 'ai', r.ai, 'createdAt', ipf_iso(r.created_at)) order by r.sort, r.name) from ipf_council_refs r), '[]'::jsonb),
    'docs', coalesce((select jsonb_agg(ipf_council_doc_json(d) order by d.received_on desc, d.created_at desc) from ipf_council_docs d), '[]'::jsonb),
    'level', (ipf_access(me) ->> 'documentos')::int,
    -- revisão automática paga (API da Anthropic): só aparece se o gestor ligar em ipf_settings
    'aiAuto', coalesce((select value from ipf_settings where key = 'conselho_ia_auto'), '') = '1')
$$;

-- ----------------------------------------------------------------------------
-- ESCRITA
-- ----------------------------------------------------------------------------
create or replace function public.ipf_ata_label(a public.ipf_atas) returns text
language sql immutable set search_path = public as $$
  select 'Ata' || case when a.number <> '' then ' nº ' || a.number else '' end || ' de ' || ipf_date_br(a.meeting_date)
$$;

create or replace function public.ipf_upsert_ata(p jsonb, me public.ipf_users) returns text
language plpgsql set search_path = public as $$
declare
  v_id text := ipf_str(p, 'id', 40);
  v_date text := ipf_str(p, 'date', 10);
  v_kind text := coalesce(nullif(ipf_str(p, 'kind'), ''), 'ordinaria');
  v_format text := coalesce(nullif(ipf_str(p, 'format'), ''), 'digital');
  v_status text := coalesce(nullif(ipf_str(p, 'status'), ''), 'rascunho');
  v_body text := left(coalesce(p ->> 'body', ''), 200000);
  old ipf_atas; a ipf_atas;
begin
  if v_id = '' then v_id := 'ata-' || left(replace(gen_random_uuid()::text, '-', ''), 12); end if;
  if v_id !~ '^[A-Za-z0-9_-]+$' then perform ipf_fail('Identificador inválido.'); end if;
  if v_date !~ '^\d{4}-\d{2}-\d{2}$' then perform ipf_fail('Informe a data da reunião.'); end if;
  if v_kind not in ('ordinaria','extraordinaria') then perform ipf_fail('Tipo de reunião inválido.'); end if;
  if v_format not in ('digital','manuscrito') then perform ipf_fail('Formato do livro inválido.'); end if;
  if v_status not in ('rascunho','aprovada') then perform ipf_fail('Situação inválida.'); end if;
  select * into old from ipf_atas where id = v_id;
  insert into ipf_atas (id, number, meeting_date, meeting_time, kind, format, book, pages, president, secretary, status, body, notes,
                        created_by, updated_by)
  values (v_id, ipf_str(p, 'number', 20), v_date, ipf_str(p, 'time', 5), v_kind, v_format, ipf_str(p, 'book', 20), ipf_str(p, 'pages', 40),
          ipf_str(p, 'president', 120), ipf_str(p, 'secretary', 120), v_status, v_body, ipf_str(p, 'notes', 2000), me.username, me.username)
  on conflict (id) do update set number = excluded.number, meeting_date = excluded.meeting_date, meeting_time = excluded.meeting_time,
    kind = excluded.kind, format = excluded.format, book = excluded.book, pages = excluded.pages, president = excluded.president,
    secretary = excluded.secretary, status = excluded.status, body = excluded.body, notes = excluded.notes,
    updated_at = now(), updated_by = me.username
  returning * into a;
  perform ipf_log_add(me, case when old.id is null then 'criou' else 'editou' end, 'ata', a.id, ipf_ata_label(a), '',
                      case when old.id is not null and old.body <> a.body then 'Texto da ata alterado' else '' end);
  return a.id;
end $$;

create or replace function public.ipf_delete_ata(v_id text, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare a ipf_atas;
begin
  select * into a from ipf_atas where id = v_id;
  if not found then return; end if;
  delete from ipf_atas where id = v_id;
  perform ipf_log_add(me, 'excluiu', 'ata', v_id, ipf_ata_label(a), '', 'Ata e anexos excluídos');
end $$;

-- PDF, Word (.docx), texto ou foto de até 10 MB, guardados no próprio banco
create or replace function public.ipf_upload_ata_file(p jsonb, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare v_ata text := ipf_str(p, 'ataId'); v_mime text := lower(ipf_str(p, 'mime', 120)); v_data bytea; a ipf_atas;
begin
  select * into a from ipf_atas where id = v_ata;
  if not found then perform ipf_fail('Ata não encontrada.'); end if;
  if v_mime not in ('application/pdf','application/vnd.openxmlformats-officedocument.wordprocessingml.document','text/plain',
                    'application/msword','image/jpeg','image/png','image/webp') then
    perform ipf_fail('Envie a ata em PDF, Word (.docx ou .doc), texto (.txt) ou foto.');
  end if;
  begin v_data := decode(coalesce(p ->> 'data', ''), 'base64'); exception when others then perform ipf_fail('Arquivo inválido.'); end;
  if length(v_data) = 0 then perform ipf_fail('Arquivo vazio.'); end if;
  if length(v_data) > 10 * 1024 * 1024 then perform ipf_fail('O arquivo passa de 10 MB. Envie um PDF mais leve (ou divida em partes).'); end if;
  if (select count(*) from ipf_ata_files where ata_id = v_ata) >= 10 then perform ipf_fail('Máximo de 10 arquivos por ata.'); end if;
  insert into ipf_ata_files (id, ata_id, name, mime, size, data, created_by)
  values ('af-' || left(replace(gen_random_uuid()::text, '-', ''), 12), v_ata, coalesce(nullif(ipf_str(p, 'name', 160), ''), 'ata'),
          v_mime, length(v_data), v_data, me.username);
  update ipf_atas set updated_at = now(), updated_by = me.username where id = v_ata;
  perform ipf_log_add(me, 'anexou', 'ata', v_ata, ipf_ata_label(a), '', 'Arquivo: ' || ipf_str(p, 'name', 160));
end $$;

create or replace function public.ipf_delete_ata_file(v_id text, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare f ipf_ata_files; a ipf_atas;
begin
  select * into f from ipf_ata_files where id = v_id;
  if not found then return; end if;
  select * into a from ipf_atas where id = f.ata_id;
  delete from ipf_ata_files where id = v_id;
  perform ipf_log_add(me, 'excluiu', 'ata', f.ata_id, ipf_ata_label(a), '', 'Arquivo: ' || f.name);
end $$;

create or replace function public.ipf_upload_council_ref(p jsonb, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare v_mime text := lower(ipf_str(p, 'mime', 120)); v_data bytea; v_id text := ipf_str(p, 'id', 40);
begin
  if v_mime not in ('application/pdf','text/plain','application/vnd.openxmlformats-officedocument.wordprocessingml.document') then
    perform ipf_fail('Envie o manual em PDF, Word (.docx) ou texto (.txt).');
  end if;
  begin v_data := decode(coalesce(p ->> 'data', ''), 'base64'); exception when others then perform ipf_fail('Arquivo inválido.'); end;
  if length(v_data) = 0 then perform ipf_fail('Arquivo vazio.'); end if;
  if length(v_data) > 15 * 1024 * 1024 then perform ipf_fail('O arquivo passa de 15 MB.'); end if;
  if v_id = '' then v_id := 'ref-' || left(replace(gen_random_uuid()::text, '-', ''), 12); end if;
  insert into ipf_council_refs (id, name, description, mime, size, data, ai, sort, created_by)
  values (v_id, coalesce(nullif(ipf_str(p, 'name', 160), ''), 'Documento'), ipf_str(p, 'description', 500), v_mime, length(v_data), v_data,
          coalesce((p ->> 'ai')::boolean, false), coalesce((p ->> 'sort')::int, 50), me.username)
  on conflict (id) do update set name = excluded.name, description = excluded.description, mime = excluded.mime, size = excluded.size,
    data = excluded.data, ai = excluded.ai;
  perform ipf_log_add(me, 'anexou', 'conselho', v_id, ipf_str(p, 'name', 160), '', 'Documento de referência');
end $$;

-- Documentos recebidos
create or replace function public.ipf_upsert_council_doc(p jsonb, me public.ipf_users) returns text
language plpgsql set search_path = public as $$
declare
  v_id text := ipf_str(p, 'id', 40);
  v_date text := ipf_str(p, 'date', 10);
  v_dir text := case when ipf_str(p, 'direction') = 'emitido' then 'emitido' else 'recebido' end;
  v_status text := coalesce(nullif(ipf_str(p, 'status'), ''), case when ipf_str(p, 'direction') = 'emitido' then 'enviado' else 'recebido' end);
  v_subject text := ipf_str(p, 'subject', 300);
  old ipf_council_docs;
begin
  if v_id = '' then v_id := 'doc-' || left(replace(gen_random_uuid()::text, '-', ''), 12); end if;
  if v_id !~ '^[A-Za-z0-9_-]+$' then perform ipf_fail('Identificador inválido.'); end if;
  if v_date !~ '^\d{4}-\d{2}-\d{2}$' then perform ipf_fail('Informe a data do documento.'); end if;
  if v_subject = '' then perform ipf_fail('Informe o assunto do documento.'); end if;
  if v_status <> all (case when v_dir = 'emitido' then array['rascunho','enviado','respondido','arquivado']
                                                    else array['recebido','em_analise','respondido','arquivado'] end) then
    perform ipf_fail('Situação inválida.');
  end if;
  select * into old from ipf_council_docs where id = v_id;
  insert into ipf_council_docs (id, direction, number, received_on, sender, kind, subject, status, notes, ata_ref, created_by, updated_by)
  values (v_id, v_dir, ipf_str(p, 'number', 40), v_date, ipf_str(p, 'sender', 160), coalesce(nullif(ipf_str(p, 'kind', 40), ''), 'outro'), v_subject, v_status,
          ipf_str(p, 'notes', 4000), ipf_str(p, 'ataRef', 40), me.username, me.username)
  on conflict (id) do update set direction = excluded.direction, number = excluded.number, received_on = excluded.received_on, sender = excluded.sender, kind = excluded.kind,
    subject = excluded.subject, status = excluded.status, notes = excluded.notes, ata_ref = excluded.ata_ref,
    updated_at = now(), updated_by = me.username;
  perform ipf_log_add(me, case when old.id is null then 'registrou' else 'alterou' end, 'documento ' || v_dir || ' do conselho', v_id, v_subject, '',
                      case when old.id is not null and old.status <> v_status then 'Situação: ' || v_status else '' end);
  return v_id;
end $$;

create or replace function public.ipf_upload_council_doc_file(p jsonb, me public.ipf_users) returns text
language plpgsql set search_path = public as $$
declare v_doc text := ipf_str(p, 'docId'); v_mime text := lower(ipf_str(p, 'mime', 120)); v_data bytea; d ipf_council_docs;
begin
  select * into d from ipf_council_docs where id = v_doc;
  if not found then perform ipf_fail('Documento não encontrado.'); end if;
  if v_mime not in ('application/pdf','application/vnd.openxmlformats-officedocument.wordprocessingml.document','application/msword',
                    'text/plain','image/jpeg','image/png','image/webp') then
    perform ipf_fail('Envie o documento em PDF, Word, texto ou foto.');
  end if;
  begin v_data := decode(coalesce(p ->> 'data', ''), 'base64'); exception when others then perform ipf_fail('Arquivo inválido.'); end;
  if length(v_data) = 0 then perform ipf_fail('Arquivo vazio.'); end if;
  if length(v_data) > 10 * 1024 * 1024 then perform ipf_fail('O arquivo passa de 10 MB.'); end if;
  if (select count(*) from ipf_council_doc_files where doc_id = v_doc) >= 10 then perform ipf_fail('Máximo de 10 arquivos por documento.'); end if;
  insert into ipf_council_doc_files (id, doc_id, name, mime, size, data, created_by)
  values ('df-' || left(replace(gen_random_uuid()::text, '-', ''), 12), v_doc, coalesce(nullif(ipf_str(p, 'name', 160), ''), 'documento'),
          v_mime, length(v_data), v_data, me.username);
  update ipf_council_docs set updated_at = now(), updated_by = me.username where id = v_doc;
  perform ipf_log_add(me, 'anexou', 'documento do conselho', v_doc, d.subject, '', 'Arquivo: ' || ipf_str(p, 'name', 160));
  return v_doc;
end $$;

-- ----------------------------------------------------------------------------
-- PONTO DE ENTRADA
-- ----------------------------------------------------------------------------
create or replace function public.ipf_conselho(req jsonb) returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare
  v_action text := coalesce(req ->> 'action', '');
  p jsonb := coalesce(req -> 'payload', '{}'::jsonb);
  me ipf_users; a ipf_atas;
  v_lvl int; v_id text; v_msg text; v_code text; v_doc text := '';
begin
  if jsonb_typeof(p) <> 'object' then p := '{}'::jsonb; end if;
  begin
    me := ipf_auth(req ->> 'token');
    v_lvl := coalesce((ipf_access(me) ->> 'documentos')::int, 0);
    if v_lvl < 1 then perform ipf_fail('A área do Conselho é restrita aos membros do Conselho.', 'FORBIDDEN'); end if;
    v_id := ipf_str(p, 'id');

    -- leitura
    if v_action = 'list' then
      return jsonb_build_object('ok', true, 'conselho', ipf_conselho_json(me));
    end if;
    if v_action = 'getAta' then
      select * into a from ipf_atas where id = v_id;
      if not found then perform ipf_fail('Ata não encontrada.'); end if;
      return jsonb_build_object('ok', true, 'ata', ipf_ata_json(a, true));
    end if;
    if v_action = 'getFile' then
      return coalesce((select jsonb_build_object('ok', true, 'file', jsonb_build_object('id', f.id, 'name', f.name, 'mime', f.mime,
                         'data', translate(encode(f.data, 'base64'), E'\n', '')))
                         from ipf_ata_files f where f.id = v_id),
                      (select jsonb_build_object('ok', true, 'file', jsonb_build_object('id', r.id, 'name', r.name, 'mime', r.mime,
                         'data', translate(encode(r.data, 'base64'), E'\n', '')))
                         from ipf_council_refs r where r.id = v_id),
                      (select jsonb_build_object('ok', true, 'file', jsonb_build_object('id', f.id, 'name', f.name, 'mime', f.mime,
                         'data', translate(encode(f.data, 'base64'), E'\n', '')))
                         from ipf_council_doc_files f where f.id = v_id),
                      jsonb_build_object('ok', false, 'error', 'Arquivo não encontrado.', 'code', 'ERROR'));
    end if;

    -- material que a Edge Function manda para a IA (só quem edita pode pedir a revisão)
    if v_action = 'reviewSource' then
      if v_lvl < 2 then perform ipf_fail('Só o Secretário do Conselho e o pastor pedem a revisão da IA.', 'FORBIDDEN'); end if;
      select * into a from ipf_atas where id = v_id;
      if not found then perform ipf_fail('Ata não encontrada.'); end if;
      return jsonb_build_object('ok', true, 'ata', ipf_ata_json(a, true),
        'files', coalesce((select jsonb_agg(jsonb_build_object('name', f.name, 'mime', f.mime, 'data', translate(encode(f.data, 'base64'), E'\n', ''))
                           order by f.created_at, f.id) from ipf_ata_files f where f.ata_id = v_id), '[]'::jsonb),
        'refs', coalesce((select jsonb_agg(jsonb_build_object('name', r.name, 'mime', r.mime,
                           'text', case when r.mime = 'text/plain' then convert_from(r.data, 'UTF8') end,
                           'data', case when r.mime <> 'text/plain' then translate(encode(r.data, 'base64'), E'\n', '') end)
                           order by r.sort, r.name) from ipf_council_refs r where r.ai), '[]'::jsonb));
    end if;

    -- estado da revisão: quem edita inicia; quem consulta também pode gravar o resultado do lote que já estava em andamento
    if v_action = 'reviewSet' then
      select * into a from ipf_atas where id = v_id for update;
      if not found then perform ipf_fail('Ata não encontrada.'); end if;
      if ipf_str(p, 'state') = 'analisando' then
        if v_lvl < 2 then perform ipf_fail('Só o Secretário do Conselho e o pastor pedem a revisão da IA.', 'FORBIDDEN'); end if;
        update ipf_atas set review_state = 'analisando', review_batch = ipf_str(p, 'batch', 120), review_error = '',
               review_model = ipf_str(p, 'model', 80), review_by = me.username where id = v_id;
        perform ipf_log_add(me, 'revisão IA', 'ata', v_id, ipf_ata_label(a), '', 'Pediu a revisão da IA');
      elsif ipf_str(p, 'state') in ('pronta', 'erro') then
        if a.review_state <> 'analisando' or a.review_batch <> ipf_str(p, 'batch', 120) then
          return jsonb_build_object('ok', true, 'ignored', true);
        end if;
        if ipf_str(p, 'state') = 'pronta' then
          update ipf_atas set review_state = 'pronta', review = p -> 'review', review_error = '', review_at = now(),
                 review_model = coalesce(nullif(ipf_str(p, 'model', 80), ''), review_model), review_done = '{}' where id = v_id;
        else
          update ipf_atas set review_state = 'erro', review_error = ipf_str(p, 'error', 1000) where id = v_id;
        end if;
      else
        perform ipf_fail('Estado inválido.');
      end if;
      select * into a from ipf_atas where id = v_id;
      return jsonb_build_object('ok', true, 'ata', ipf_ata_json(a, true));
    end if;

    -- escrita: Secretário do Conselho e gestor
    if v_lvl < 2 then perform ipf_fail('Só o Secretário do Conselho e o pastor alteram as atas. O Conselho consulta.', 'FORBIDDEN'); end if;
    perform pg_advisory_xact_lock(hashtext('ipf_conselho'));
    case v_action
      when 'upsertAta' then v_id := ipf_upsert_ata(p, me);
      when 'deleteAta' then perform ipf_delete_ata(v_id, me);
      when 'uploadFile' then perform ipf_upload_ata_file(p, me); v_id := ipf_str(p, 'ataId');
      when 'deleteFile' then
        select ata_id into v_id from ipf_ata_files where id = ipf_str(p, 'id');
        perform ipf_delete_ata_file(ipf_str(p, 'id'), me);
      -- revisão feita no claude.ai e colada de volta no sistema
      when 'reviewSave' then
        if jsonb_typeof(p -> 'review') <> 'object' or jsonb_typeof(p -> 'review' -> 'ajustes') <> 'array' then
          perform ipf_fail('A resposta colada não está no formato esperado.');
        end if;
        if length((p -> 'review')::text) > 300000 then perform ipf_fail('A resposta colada é grande demais.'); end if;
        select * into a from ipf_atas where id = v_id;
        if not found then perform ipf_fail('Ata não encontrada.'); end if;
        update ipf_atas set review = p -> 'review', review_state = 'pronta', review_error = '', review_batch = '',
               review_model = coalesce(nullif(ipf_str(p, 'model', 80), ''), 'Claude (claude.ai)'), review_at = now(),
               review_by = me.username, review_done = '{}' where id = v_id;
        perform ipf_log_add(me, 'revisão IA', 'ata', v_id, ipf_ata_label(a), '', 'Gravou a revisão feita no Claude');
      when 'markDone' then
        update ipf_atas set review_done = case when coalesce((p ->> 'done')::boolean, false)
                 then array(select distinct x from unnest(review_done || array[ipf_str(p, 'item', 20)]) x)
                 else array_remove(review_done, ipf_str(p, 'item', 20)) end
         where id = v_id;
      when 'upsertDoc' then v_doc := ipf_upsert_council_doc(p, me); v_id := '';
      when 'deleteDoc' then
        perform ipf_log_add(me, 'excluiu', 'documento do conselho', v_id, coalesce((select subject from ipf_council_docs where id = v_id), ''), '', '');
        delete from ipf_council_docs where id = v_id; v_id := '';
      when 'uploadDocFile' then v_doc := ipf_upload_council_doc_file(p, me); v_id := '';
      when 'deleteDocFile' then delete from ipf_council_doc_files where id = v_id; v_id := '';
      when 'uploadRef' then perform ipf_require_admin(me); perform ipf_upload_council_ref(p, me);
      when 'deleteRef' then perform ipf_require_admin(me); delete from ipf_council_refs where id = v_id;
      else perform ipf_fail('Ação desconhecida: ' || v_action);
    end case;

    select * into a from ipf_atas where id = v_id;
    return jsonb_build_object('ok', true, 'conselho', ipf_conselho_json(me), 'docId', v_doc,
                              'ata', case when a.id is not null then ipf_ata_json(a, true) end);
  exception when others then
    get stacked diagnostics v_msg = message_text, v_code = pg_exception_hint;
    if coalesce(v_code, '') not in ('AUTH', 'FORBIDDEN', 'ERROR') then
      raise log 'ipf_conselho % falhou: %', v_action, v_msg;
      if v_code is null or v_code = '' then v_code := 'ERROR'; end if;
    end if;
    return jsonb_build_object('ok', false, 'error', v_msg, 'code', v_code);
  end;
end $$;

-- o público só chama a função de entrada
do $$
declare f record;
begin
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('ipf_ata_files_json','ipf_ata_json','ipf_conselho_json','ipf_ata_label',
              'ipf_upsert_ata','ipf_delete_ata','ipf_upload_ata_file','ipf_delete_ata_file','ipf_upload_council_ref','ipf_conselho',
              'ipf_council_doc_json','ipf_upsert_council_doc','ipf_upload_council_doc_file','ipf_import_ata_tmp') loop
    execute format('revoke all on function %s from public, anon, authenticated', f.sig);
  end loop;
end $$;
grant execute on function public.ipf_conselho(jsonb) to anon, authenticated;
