-- =============================================================================
-- Gestão de Programações · IP Filadélfia — banco de dados no Supabase
--
-- Tabelas com prefixo ipf_ (não interferem em outras tabelas do projeto).
-- O site nunca lê as tabelas direto: todas têm RLS ligado e nenhuma política,
-- e o acesso passa só pela função ipf_api (mesmas regras do antigo Code.gs).
-- O Apps Script continua só como "carteiro" (e-mails e WhatsApp), chamando
-- ipf_carteiro / ipf_carteiro_feito com uma senha guardada em ipf_settings.
-- =============================================================================

create extension if not exists pgcrypto with schema extensions;

-- ----------------------------------------------------------------------------
-- TABELAS
-- ----------------------------------------------------------------------------
create table if not exists public.ipf_users (
  id            text primary key,
  name          text not null,
  username      text not null,
  role          text not null default 'user' check (role in ('admin', 'user')),
  active        boolean not null default true,
  password_hash text not null default '',
  email         text not null default '',
  phone         text not null default '',
  created_at    timestamptz not null default now()
);
create unique index if not exists ipf_users_username_key on public.ipf_users (lower(username));
-- etapa 1 (dez/2026): funções na igreja e aceite do aviso de privacidade (LGPD)
alter table public.ipf_users add column if not exists profiles text[] not null default '{}';
alter table public.ipf_users add column if not exists privacy_accepted_at timestamptz;


create table if not exists public.ipf_ministries (
  id          text primary key,
  name        text not null,
  leader      text not null default '',
  color       text not null default '#4f46e5',
  description text not null default '',
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create table if not exists public.ipf_events (
  id                text primary key,
  title             text not null,
  ministry_id       text not null default '',
  status            text not null default 'Pendente',
  date              text not null default '',      -- AAAA-MM-DD
  time              text not null default '',      -- HH:MM
  location          text not null default '',
  responsible       text not null default '',
  description       text not null default '',
  responsible_email text not null default '',
  responsible_phone text not null default '',
  created_by        text not null default '',      -- id do login dono
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  updated_by        text not null default '',      -- username
  reminder_sent_at  timestamptz
);
create index if not exists ipf_events_date_idx on public.ipf_events (date);

-- etapa 2 (dez/2026): rol de membros. Datas em texto AAAA-MM-DD, como nas programações.
create table if not exists public.ipf_people (
  id               text primary key,
  name             text not null,
  sex              text not null default '' check (sex in ('', 'M', 'F')),
  birth_date       text not null default '',
  marital_status   text not null default '',
  wedding_date     text not null default '',
  status           text not null default 'comungante'
                   check (status in ('comungante','nao_comungante','rol_separado','congregado','visitante','ex_membro','falecido')),
  mobile           text not null default '',
  phone            text not null default '',
  email            text not null default '',
  address          text not null default '',
  district         text not null default '',
  zip              text not null default '',
  city             text not null default '',
  family           text not null default '',
  societies        text[] not null default '{}',
  offices          text[] not null default '{}',
  ebd_student      boolean not null default false,
  baptism_date     text not null default '',
  baptism_church   text not null default '',
  profession_date  text not null default '',
  admission_date   text not null default '',
  admission_type   text not null default '',
  origin_church    text not null default '',
  notes            text not null default '',
  consent_at       timestamptz,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  updated_by       text not null default ''
);
-- dez/2026: aniversário só com dia e mês (MM-DD), para quem não tem o ano de nascimento.
-- Quando a data de nascimento está completa, este campo acompanha o dia/mês dela.
alter table public.ipf_people add column if not exists birthday text not null default '';
update public.ipf_people set birthday = substr(birth_date, 6, 5)
 where birth_date ~ '^\d{4}-\d{2}-\d{2}$' and birthday <> substr(birth_date, 6, 5);
create index if not exists ipf_people_name_idx on public.ipf_people (lower(name));
-- dez/2026: movimentações do rol com data (ida para o Rol Separado, reintegração, exclusão...).
-- Só o Secretário do Conselho (e o gestor) registra; o Conselho consulta.
create table if not exists public.ipf_person_moves (
  id           text primary key,
  person_id    text not null references public.ipf_people (id) on delete cascade,
  date         text not null,                      -- AAAA-MM-DD
  from_status  text not null default '',
  to_status    text not null,
  ata          text not null default '',           -- nº/data da ata do Conselho
  reason       text not null default '',
  created_at   timestamptz not null default now(),
  created_by   text not null default ''
);
create index if not exists ipf_person_moves_person_idx on public.ipf_person_moves (person_id, date);

-- FINANCEIRO (etapa 3): contas (conta-mãe e subcontas), categorias, lançamentos e comprovantes
create table if not exists public.ipf_fin_accounts (
  id              text primary key,
  name            text not null,
  parent_id       text references public.ipf_fin_accounts (id) on delete restrict,
  kind            text not null default 'corrente' check (kind in ('banco','corrente','caixa','capital','poupanca','aplicacao')),
  opening_balance numeric(14,2) not null default 0,
  opening_date    text not null default '',
  active          boolean not null default true,
  sort            int not null default 0,
  created_at      timestamptz not null default now()
);
create table if not exists public.ipf_fin_categories (
  id         text primary key,
  name       text not null,
  kind       text not null check (kind in ('receita','despesa','interno')),
  grp        text not null default '',
  presb      boolean not null default false,   -- entra na base dos 7% do Presbitério (dízimos e ofertas)
  active     boolean not null default true,
  sort       int not null default 0
);
create table if not exists public.ipf_fin_entries (
  id            text primary key,
  date          text not null,
  kind          text not null check (kind in ('receita','despesa','transferencia')),
  description   text not null default '',
  amount        numeric(14,2) not null check (amount > 0),
  account_id    text not null references public.ipf_fin_accounts (id),
  to_account_id text references public.ipf_fin_accounts (id),
  category_id   text references public.ipf_fin_categories (id),
  method        text not null default '',
  fund          text not null default '',
  notes         text not null default '',
  created_at    timestamptz not null default now(),
  created_by    text not null default '',
  updated_at    timestamptz not null default now(),
  updated_by    text not null default ''
);
create index if not exists ipf_fin_entries_date_idx on public.ipf_fin_entries (date);
create table if not exists public.ipf_fin_files (
  id         text primary key,
  entry_id   text not null references public.ipf_fin_entries (id) on delete cascade,
  name       text not null default '',
  mime       text not null default '',
  size       int not null default 0,
  data       bytea not null,
  created_at timestamptz not null default now(),
  created_by text not null default ''
);
create index if not exists ipf_fin_files_entry_idx on public.ipf_fin_files (entry_id);

-- EBD: salas, temas (com as lições), alunos matriculados e chamadas de cada domingo
create table if not exists public.ipf_ebd_rooms (
  id          text primary key,
  name        text not null,
  audience    text not null default '',          -- público: adultos, jovens, crianças de 4 a 6 anos...
  place       text not null default '',
  teacher_ids text[] not null default '{}',      -- logins de professor que fazem a chamada desta sala
  active      boolean not null default true,
  sort        int not null default 0,
  created_at  timestamptz not null default now()
);
create table if not exists public.ipf_ebd_themes (
  id          text primary key,
  room_id     text not null references public.ipf_ebd_rooms (id) on delete cascade,
  title       text not null,
  material    text not null default '',          -- revista ou livro usado
  start_date  text not null default '',
  end_date    text not null default '',
  lessons     jsonb not null default '[]'::jsonb, -- [{date, title, teacher}]
  notes       text not null default '',
  updated_at  timestamptz not null default now(),
  updated_by  text not null default ''
);
create table if not exists public.ipf_ebd_students (
  person_id  text primary key references public.ipf_people (id) on delete cascade,
  room_id    text not null references public.ipf_ebd_rooms (id) on delete cascade,
  since      text not null default ''
);
create table if not exists public.ipf_ebd_classes (
  id            text primary key,
  room_id       text not null references public.ipf_ebd_rooms (id) on delete cascade,
  date          text not null,
  theme_id      text references public.ipf_ebd_themes (id) on delete set null,
  lesson        text not null default '',
  teacher       text not null default '',
  present       text[] not null default '{}',   -- pessoas do rol presentes
  visitors      int not null default 0,         -- visitantes sem cadastro
  visitor_names text not null default '',
  bibles        int not null default 0,
  offering      numeric(12,2) not null default 0,
  notes         text not null default '',
  n_com         int not null default 0,         -- retrato da chamada no dia em que foi salva
  n_naocom      int not null default 0,
  n_visit       int not null default 0,
  created_at    timestamptz not null default now(),
  created_by    text not null default '',
  updated_at    timestamptz not null default now(),
  updated_by    text not null default '',
  unique (room_id, date)
);
create index if not exists ipf_ebd_classes_date_idx on public.ipf_ebd_classes (date);
-- chamada com falta justificada (aluno servindo em outro trabalho da igreja na hora da aula) e retrato dos alunos da sala no dia
alter table public.ipf_ebd_classes add column if not exists justified text[] not null default '{}';
alter table public.ipf_ebd_classes add column if not exists reasons   jsonb  not null default '{}'::jsonb; -- {personId: motivo}
alter table public.ipf_ebd_classes add column if not exists roster    text[] not null default '{}';     -- alunos da sala quando a chamada foi salva
-- domingos de classe única: todas as salas juntas, com tema e preletor próprios
create table if not exists public.ipf_ebd_specials (
  id          text primary key,
  date        text not null unique,
  title       text not null,
  speaker     text not null default '',
  place       text not null default '',
  notes       text not null default '',
  updated_at  timestamptz not null default now(),
  updated_by  text not null default ''
);
-- prêmios de frequência: período, frequência mínima e quantos premiados
create table if not exists public.ipf_ebd_awards (
  id          text primary key,
  title       text not null,
  prize       text not null default '',
  start_date  text not null,
  end_date    text not null,
  min_pct     int not null default 90,
  top_n       int not null default 0,              -- 0 = todos que alcançarem a frequência mínima
  room_id     text references public.ipf_ebd_rooms (id) on delete set null,  -- vazio = todas as salas
  notes       text not null default '',
  updated_at  timestamptz not null default now(),
  updated_by  text not null default ''
);

-- contas e categorias iniciais, iguais às da planilha do caixa (o tesoureiro pode mudar depois)
insert into public.ipf_fin_accounts (id, name, parent_id, kind, sort) values
  ('a-sicoob', 'SICOOB', null, 'banco', 1),
  ('a-sicoob-cc', 'Conta Corrente', 'a-sicoob', 'corrente', 2),
  ('a-sicoob-projeto', 'Conta Corrente · Projeto Casa Nova', 'a-sicoob', 'corrente', 3),
  ('a-sicoob-capital', 'Conta Capital', 'a-sicoob', 'capital', 4),
  ('a-sicoob-poupanca', 'Poupança Cooperada', 'a-sicoob', 'poupanca', 5),
  ('a-sicoob-rdc', 'Aplicação RDC', 'a-sicoob', 'aplicacao', 6),
  ('a-sicoob-resgate', 'Aplicação Resgate Automático', 'a-sicoob', 'aplicacao', 7),
  ('a-caixa', 'Caixa físico (espécie)', null, 'caixa', 8)
on conflict (id) do nothing;

insert into public.ipf_fin_categories (id, name, kind, grp, presb, sort) values
  ('c-dizofe', 'Dízimos e ofertas', 'receita', 'Dízimos e ofertas', true, 10),
  ('c-dizimos', 'Dízimos', 'receita', 'Dízimos e ofertas', true, 11),
  ('c-ofertas', 'Ofertas', 'receita', 'Dízimos e ofertas', true, 12),
  ('c-casanova', 'Oferta especial · Projeto Casa Nova', 'receita', 'Ofertas especiais', false, 20),
  ('c-ofesp', 'Outras ofertas especiais', 'receita', 'Ofertas especiais', false, 21),
  ('c-rendim', 'Rendimentos e juros', 'receita', 'Outras receitas', false, 30),
  ('c-outrec', 'Outras receitas', 'receita', 'Outras receitas', false, 31),
  ('c-congruas', 'Côngruas pastorais', 'despesa', 'Pessoas', false, 100),
  ('c-ferias', 'Férias do pastor', 'despesa', 'Pessoas', false, 101),
  ('c-decimo', '13º do pastor', 'despesa', 'Pessoas', false, 102),
  ('c-saude', 'Plano de saúde', 'despesa', 'Pessoas', false, 103),
  ('c-ajuda', 'Ajuda de custo', 'despesa', 'Pessoas', false, 104),
  ('c-telefone', 'Telefonia pastoral', 'despesa', 'Pessoas', false, 105),
  ('c-inss', 'INSS', 'despesa', 'Pessoas', false, 106),
  ('c-treinam', 'Treinamentos', 'despesa', 'Pessoas', false, 107),
  ('c-transp', 'Transporte e deslocamentos', 'despesa', 'Pessoas', false, 108),
  ('c-livros', 'Livros', 'despesa', 'Pessoas', false, 109),
  ('c-contador', 'Contador(a)', 'despesa', 'Pessoas', false, 110),
  ('c-zeladora', 'Zeladoria', 'despesa', 'Pessoas', false, 111),
  ('c-pastaux', 'Pastor auxiliar', 'despesa', 'Pessoas', false, 112),
  ('c-instlouvor', 'Instrutor de louvor', 'despesa', 'Pessoas', false, 113),
  ('c-instcoral', 'Instrutor de coral', 'despesa', 'Pessoas', false, 114),
  ('c-maoobra', 'Mão de obra e serviços', 'despesa', 'Pessoas', false, 115),
  ('c-outpess', 'Outras despesas com pessoas', 'despesa', 'Pessoas', false, 119),
  ('c-aluguel', 'Aluguel do templo', 'despesa', 'Administrativas', false, 200),
  ('c-energia', 'Energia elétrica', 'despesa', 'Administrativas', false, 201),
  ('c-agua', 'Água e esgoto', 'despesa', 'Administrativas', false, 202),
  ('c-iptu', 'IPTU', 'despesa', 'Administrativas', false, 203),
  ('c-presb', 'Presbitério e Supremo Concílio', 'despesa', 'Administrativas', false, 204),
  ('c-consumo', 'Material de consumo', 'despesa', 'Administrativas', false, 205),
  ('c-grafica', 'Serviços gráficos', 'despesa', 'Administrativas', false, 206),
  ('c-internet', 'Internet', 'despesa', 'Administrativas', false, 207),
  ('c-expediente', 'Material de expediente', 'despesa', 'Administrativas', false, 208),
  ('c-tarifas', 'Tarifas bancárias', 'despesa', 'Administrativas', false, 209),
  ('c-impostos', 'Impostos e IRRF', 'despesa', 'Administrativas', false, 210),
  ('c-outadm', 'Outras despesas administrativas', 'despesa', 'Administrativas', false, 219),
  ('c-equip', 'Aquisição de equipamentos', 'despesa', 'Manutenção e patrimônio', false, 300),
  ('c-manequip', 'Manutenção de equipamentos', 'despesa', 'Manutenção e patrimônio', false, 301),
  ('c-manmoveis', 'Manutenção de móveis', 'despesa', 'Manutenção e patrimônio', false, 302),
  ('c-manpredial', 'Manutenção predial e segurança', 'despesa', 'Manutenção e patrimônio', false, 303),
  ('c-alugequip', 'Aluguel de equipamentos', 'despesa', 'Manutenção e patrimônio', false, 304),
  ('c-limpeza', 'Material de limpeza', 'despesa', 'Manutenção e patrimônio', false, 305),
  ('c-imovel', 'Aquisição de imóvel ou terreno', 'despesa', 'Manutenção e patrimônio', false, 306),
  ('c-outman', 'Outras despesas de manutenção', 'despesa', 'Manutenção e patrimônio', false, 309),
  ('c-infantil', 'Departamento Infantil', 'despesa', 'Eventos e evangelismo', false, 400),
  ('c-louvor', 'Ministério de Louvor', 'despesa', 'Eventos e evangelismo', false, 401),
  ('c-ebd', 'Escola Bíblica Dominical', 'despesa', 'Eventos e evangelismo', false, 402),
  ('c-familia', 'Ministérios de Família', 'despesa', 'Eventos e evangelismo', false, 403),
  ('c-diaconia', 'Junta Diaconal', 'despesa', 'Eventos e evangelismo', false, 404),
  ('c-conselho', 'Conselho', 'despesa', 'Eventos e evangelismo', false, 405),
  ('c-uph', 'UPH', 'despesa', 'Eventos e evangelismo', false, 406),
  ('c-saf', 'SAF', 'despesa', 'Eventos e evangelismo', false, 407),
  ('c-ump', 'UMP', 'despesa', 'Eventos e evangelismo', false, 408),
  ('c-upa', 'UPA', 'despesa', 'Eventos e evangelismo', false, 409),
  ('c-missoes', 'Acolhimento e Junta de Missões', 'despesa', 'Eventos e evangelismo', false, 410),
  ('c-outeventos', 'Outras despesas com eventos', 'despesa', 'Eventos e evangelismo', false, 419),
  ('c-aclass', 'A classificar', 'despesa', 'A classificar', false, 900),
  ('c-interno', 'Aplicações, resgates e acertos entre contas', 'interno', 'Movimento entre contas', false, 990)
on conflict (id) do nothing;

create table if not exists public.ipf_log (
  id        text primary key,
  at        timestamptz not null default clock_timestamp(),
  user_id   text not null default '',
  username  text not null default '',
  action    text not null default '',
  entity    text not null default '',
  entity_id text not null default '',
  title     text not null default '',
  owner     text not null default '',
  details   text not null default '',
  alert     boolean not null default false
);
create index if not exists ipf_log_at_idx on public.ipf_log (at desc);

-- índices das chaves estrangeiras (recomendação do Supabase; deixam exclusões e filtros mais rápidos)
create index if not exists ipf_fin_accounts_parent_idx   on public.ipf_fin_accounts (parent_id);
create index if not exists ipf_fin_entries_account_idx   on public.ipf_fin_entries (account_id);
create index if not exists ipf_fin_entries_to_account_idx on public.ipf_fin_entries (to_account_id);
create index if not exists ipf_fin_entries_category_idx  on public.ipf_fin_entries (category_id);
create index if not exists ipf_ebd_students_room_idx     on public.ipf_ebd_students (room_id);
create index if not exists ipf_ebd_themes_room_idx       on public.ipf_ebd_themes (room_id);
create index if not exists ipf_ebd_classes_theme_idx     on public.ipf_ebd_classes (theme_id);
create index if not exists ipf_ebd_awards_room_idx       on public.ipf_ebd_awards (room_id);

create table if not exists public.ipf_sessions (
  token      uuid primary key default gen_random_uuid(),
  user_id    text not null,
  expires_at timestamptz not null
);

create table if not exists public.ipf_login_fails (
  username text primary key,
  fails    int not null default 0,
  last_at  timestamptz not null default now()
);

-- e-mails de alerta aos administradores, enviados pelo Apps Script (carteiro)
create table if not exists public.ipf_outbox (
  id         bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  to_emails  text[] not null,
  subject    text not null,
  body       text not null,
  sent_at    timestamptz,
  error      text
);

create table if not exists public.ipf_settings (
  key   text primary key,
  value text not null default ''
);
insert into public.ipf_settings (key, value)
values ('carteiro_secret', encode(extensions.gen_random_bytes(24), 'hex'))
on conflict (key) do nothing;

-- na primeira aplicação, quem já usava o sistema (sem ser administrador) vira "Líder de ministério ou sociedade",
-- para continuar com acesso às programações
do $$
begin
  if not exists (select 1 from public.ipf_settings where key = 'migr_perfis_v1') then
    update public.ipf_users set profiles = array['lider'] where role <> 'admin' and profiles = '{}';
    insert into public.ipf_settings (key, value) values ('migr_perfis_v1', now()::text);
  end if;
end $$;

-- ninguém de fora acessa as tabelas diretamente
do $$
declare t text;
begin
  foreach t in array array['ipf_users','ipf_ministries','ipf_events','ipf_log','ipf_sessions','ipf_login_fails','ipf_outbox','ipf_settings','ipf_people','ipf_person_moves',
                        'ipf_fin_accounts','ipf_fin_categories','ipf_fin_entries','ipf_fin_files',
                        'ipf_ebd_rooms','ipf_ebd_themes','ipf_ebd_students','ipf_ebd_classes','ipf_ebd_specials','ipf_ebd_awards'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
  end loop;
end $$;

-- ----------------------------------------------------------------------------
-- UTILITÁRIOS
-- ----------------------------------------------------------------------------
create or replace function public.ipf_fail(msg text, code text default 'ERROR') returns void
language plpgsql set search_path = public as $$
begin
  raise exception using message = msg, hint = code;
end $$;

create or replace function public.ipf_str(p jsonb, k text, maxlen int default null) returns text
language sql immutable set search_path = public as $$
  select case when maxlen is null then s else left(s, maxlen) end
  from (select btrim(coalesce(p ->> k, '')) as s) x
$$;

-- formato antigo (SHA-256 com sal fixo): só para conferir senhas ainda não convertidas
create or replace function public.ipf_hash_legacy(pass text) returns text
language sql immutable set search_path = public, extensions as $$
  select 'sha256:' || encode(extensions.digest(convert_to('ipf::' || pass, 'UTF8'), 'sha256'), 'hex')
$$;

-- senhas novas: bcrypt (sal aleatório por senha, custo 10)
create or replace function public.ipf_hash(pass text) returns text
language sql volatile set search_path = public, extensions as $$
  select extensions.crypt(pass, extensions.gen_salt('bf', 10))
$$;

-- confere a senha nos dois formatos
create or replace function public.ipf_check_password(pass text, stored text) returns boolean
language sql stable set search_path = public, extensions as $$
  select case
    when coalesce(stored, '') = '' or coalesce(pass, '') = '' then false
    when stored like 'sha256:%' then stored = public.ipf_hash_legacy(pass)
    when stored like '$2%' then stored = extensions.crypt(pass, stored)
    else false end
$$;

create or replace function public.ipf_min_password(pass text) returns void
language plpgsql set search_path = public as $$
begin
  if length(coalesce(pass, '')) < 6 then perform ipf_fail('A senha deve ter ao menos 6 caracteres.'); end if;
end $$;

-- funções na igreja que um login pode ter (além de administrador = gestor/dono do sistema)
create or replace function public.ipf_profile_names() returns jsonb
language sql immutable set search_path = public as $$
  select '{"conselho":"Conselho (pastores e presbíteros)","secretario":"Secretário do Conselho",
           "tesoureiro":"Tesoureiro","professor":"Professor da EBD","secretario_ebd":"Secretário da EBD",
           "lider":"Líder de ministério ou sociedade"}'::jsonb
$$;

-- nível de acesso de cada login em cada módulo: 0 = sem acesso, 1 = consulta, 2 = edita
--   Programações: líderes e Conselho editam
--   Membros: só o Secretário do Conselho edita; o Conselho consulta
--   Financeiro: o Tesoureiro edita; o Conselho consulta
--   EBD: o Secretário da EBD cuida das salas, temas e alunos; o professor faz a chamada da sua sala; o Conselho consulta
--   Atas e documentos: o Secretário do Conselho edita; o Conselho consulta
--   Patrimônio: o Conselho consulta
--   Painel do Gestor: só administradores, que editam tudo
create or replace function public.ipf_access(me public.ipf_users) returns jsonb
language sql stable set search_path = public as $$
  with f as (
    select me.role = 'admin' as adm,
           coalesce(me.profiles, '{}') && array['conselho','secretario'] as cons,
           'secretario' = any(coalesce(me.profiles, '{}')) as sec,
           'tesoureiro' = any(coalesce(me.profiles, '{}')) as tes,
           coalesce(me.profiles, '{}') && array['professor','secretario_ebd'] as prof,
           'lider' = any(coalesce(me.profiles, '{}')) as lid)
  select jsonb_build_object(
    'programacoes', case when adm or cons or lid then 2 else 0 end,
    'membros',      case when adm or sec then 2 when cons then 1 else 0 end,
    'financeiro',   case when adm or tes then 2 when cons then 1 else 0 end,
    'ebd',          case when adm or prof then 2 when cons then 1 else 0 end,
    'documentos',   case when adm or sec then 2 when cons then 1 else 0 end,
    'patrimonio',   case when adm then 2 when cons then 1 else 0 end,
    'gestor',       case when adm then 2 else 0 end)
  from f
$$;

create or replace function public.ipf_require(me public.ipf_users, modulo text, nivel int) returns void
language plpgsql set search_path = public as $$
begin
  if coalesce((ipf_access(me) ->> modulo)::int, 0) < nivel then
    perform ipf_fail(case when nivel >= 2 then 'O seu perfil não permite alterar este módulo.'
                          else 'O seu perfil não tem acesso a este módulo.' end, 'FORBIDDEN');
  end if;
end $$;

create or replace function public.ipf_clean_profiles(v jsonb) returns text[]
language sql immutable set search_path = public as $$
  select coalesce(array_agg(distinct x order by x), '{}')
    from jsonb_array_elements_text(case when jsonb_typeof(v) = 'array' then v else '[]'::jsonb end) x
   where ipf_profile_names() ? x
$$;

create or replace function public.ipf_is_email(v text) returns boolean
language sql immutable set search_path = public as $$
  select coalesce(v, '') ~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
$$;

-- só os dígitos com o código do país (Brasil por padrão), ou '' se inválido
create or replace function public.ipf_phone_digits(v text) returns text
language plpgsql immutable set search_path = public as $$
declare d text := regexp_replace(coalesce(v, ''), '\D', '', 'g');
begin
  if length(d) in (10, 11) then d := '55' || d; end if;
  return case when length(d) between 12 and 15 then d else '' end;
end $$;

create or replace function public.ipf_valid_id(id text, prefix text) returns text
language sql volatile set search_path = public as $$
  select case when coalesce(id, '') ~ '^[a-z]-[A-Za-z0-9_-]{1,40}$' then id
              else prefix || '-' || left(replace(gen_random_uuid()::text, '-', ''), 12) end
$$;

create or replace function public.ipf_iso(t timestamptz) returns text
language sql immutable set search_path = public as $$
  select case when t is null then '' else to_char(t at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"') end
$$;

create or replace function public.ipf_date_br(iso text) returns text
language sql immutable set search_path = public as $$
  select case when coalesce(iso, '') ~ '^\d{4}-\d{2}-\d{2}$'
              then substr(iso, 9, 2) || '/' || substr(iso, 6, 2) || '/' || substr(iso, 1, 4)
              else coalesce(iso, '') end
$$;

create or replace function public.ipf_username_of(uid text) returns text
language sql stable set search_path = public as $$
  select case when coalesce(uid, '') = '' then ''
              else coalesce((select username from ipf_users where id = uid), uid) end
$$;

create or replace function public.ipf_ministry_name(mid text) returns text
language sql stable set search_path = public as $$
  select case when coalesce(mid, '') = '' then ''
              else coalesce((select name from ipf_ministries where id = mid), mid) end
$$;

-- ----------------------------------------------------------------------------
-- CONVERSÃO PARA O FORMATO DO SITE
-- ----------------------------------------------------------------------------
create or replace function public.ipf_user_json(u public.ipf_users, with_contacts boolean) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_object('id', u.id, 'name', u.name, 'username', u.username,
           'role', case when u.role = 'admin' then 'admin' else 'user' end, 'active', u.active,
           'profiles', to_jsonb(coalesce(u.profiles, '{}')))
         || case when with_contacts then jsonb_build_object('email', u.email, 'phone', u.phone,
                   'privacyAcceptedAt', ipf_iso(u.privacy_accepted_at), 'access', ipf_access(u)) else '{}'::jsonb end
$$;

create or replace function public.ipf_event_json(e public.ipf_events) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_object(
    'id', e.id, 'title', e.title, 'ministryId', e.ministry_id, 'status', e.status, 'date', e.date, 'time', e.time,
    'location', e.location, 'responsible', e.responsible, 'description', e.description,
    'responsibleEmail', e.responsible_email, 'responsiblePhone', e.responsible_phone,
    'createdBy', e.created_by, 'reminderSentAt', ipf_iso(e.reminder_sent_at),
    'updatedAt', ipf_iso(e.updated_at), 'updatedBy', e.updated_by)
$$;

create or replace function public.ipf_log_json(l public.ipf_log) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_object('id', l.id, 'at', ipf_iso(l.at), 'userId', l.user_id, 'username', l.username,
    'action', l.action, 'entity', l.entity, 'entityId', l.entity_id, 'title', l.title, 'owner', l.owner,
    'details', l.details, 'alert', l.alert)
$$;

create or replace function public.ipf_person_json(x public.ipf_people) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_object(
    'id', x.id, 'name', x.name, 'sex', x.sex, 'birthDate', x.birth_date, 'birthday', x.birthday, 'maritalStatus', x.marital_status,
    'weddingDate', x.wedding_date, 'status', x.status, 'mobile', x.mobile, 'phone', x.phone, 'email', x.email,
    'address', x.address, 'district', x.district, 'zip', x.zip, 'city', x.city, 'family', x.family,
    'societies', to_jsonb(x.societies), 'offices', to_jsonb(x.offices), 'ebdStudent', x.ebd_student,
    'baptismDate', x.baptism_date, 'baptismChurch', x.baptism_church, 'professionDate', x.profession_date,
    'admissionDate', x.admission_date, 'admissionType', x.admission_type, 'originChurch', x.origin_church,
    'notes', x.notes, 'consentAt', ipf_iso(x.consent_at), 'updatedAt', ipf_iso(x.updated_at), 'updatedBy', x.updated_by,
    'moves', coalesce((select jsonb_agg(jsonb_build_object('id', m.id, 'date', m.date, 'from', m.from_status, 'to', m.to_status,
        'ata', m.ata, 'reason', m.reason, 'by', m.created_by) order by m.date, m.created_at)
      from ipf_person_moves m where m.person_id = x.id), '[]'::jsonb))
$$;

create or replace function public.ipf_fin_json() returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_object(
    'accounts', coalesce((select jsonb_agg(jsonb_build_object('id', a.id, 'name', a.name, 'parentId', coalesce(a.parent_id, ''),
        'kind', a.kind, 'openingBalance', a.opening_balance, 'openingDate', a.opening_date, 'active', a.active, 'sort', a.sort)
        order by a.sort, a.name) from ipf_fin_accounts a), '[]'::jsonb),
    'categories', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'kind', c.kind, 'grp', c.grp,
        'presb', c.presb, 'active', c.active, 'sort', c.sort) order by c.sort, c.name) from ipf_fin_categories c), '[]'::jsonb),
    'entries', coalesce((select jsonb_agg(jsonb_build_object('id', e.id, 'date', e.date, 'kind', e.kind, 'description', e.description,
        'amount', e.amount, 'accountId', e.account_id, 'toAccountId', coalesce(e.to_account_id, ''), 'categoryId', coalesce(e.category_id, ''),
        'method', e.method, 'fund', e.fund, 'notes', e.notes, 'updatedAt', ipf_iso(e.updated_at), 'updatedBy', e.updated_by,
        'files', coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'name', f.name, 'mime', f.mime, 'size', f.size) order by f.created_at)
                           from ipf_fin_files f where f.entry_id = e.id), '[]'::jsonb))
        order by e.date, e.created_at, e.id) from ipf_fin_entries e), '[]'::jsonb))
$$;

-- quem organiza a EBD (salas, temas, alunos): o gestor e o Secretário da EBD
create or replace function public.ipf_ebd_manager(me public.ipf_users) returns boolean
language sql stable set search_path = public as $$
  select me.role = 'admin' or 'secretario_ebd' = any(coalesce(me.profiles, '{}'))
$$;

-- o professor só vê os alunos das salas em que dá aula; quem organiza e o Conselho veem o rol inteiro
create or replace function public.ipf_ebd_json(me public.ipf_users) returns jsonb
language sql stable set search_path = public as $$
  with mine as (select id from ipf_ebd_rooms r where ipf_ebd_manager(me) or (ipf_access(me) ->> 'ebd')::int = 1 or me.id = any(r.teacher_ids))
  select jsonb_build_object(
    'manager', ipf_ebd_manager(me),
    'rooms', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'name', r.name, 'audience', r.audience, 'place', r.place,
        'teacherIds', to_jsonb(r.teacher_ids), 'active', r.active, 'sort', r.sort) order by r.sort, r.name) from ipf_ebd_rooms r), '[]'::jsonb),
    'themes', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'roomId', t.room_id, 'title', t.title, 'material', t.material,
        'startDate', t.start_date, 'endDate', t.end_date, 'lessons', t.lessons, 'notes', t.notes,
        'updatedAt', ipf_iso(t.updated_at), 'updatedBy', t.updated_by) order by t.start_date, t.title) from ipf_ebd_themes t), '[]'::jsonb),
    'students', coalesce((select jsonb_agg(jsonb_build_object('personId', s.person_id, 'roomId', s.room_id, 'since', s.since))
        from ipf_ebd_students s where s.room_id in (select id from mine)), '[]'::jsonb),
    'people', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'name', x.name, 'status', x.status, 'birthDate', x.birth_date, 'birthday', x.birthday)
        order by lower(x.name)) from ipf_people x
        where (ipf_ebd_manager(me) or (ipf_access(me) ->> 'ebd')::int = 1) and x.status not in ('ex_membro','falecido')
           or x.id in (select s.person_id from ipf_ebd_students s where s.room_id in (select id from mine))
           or x.id in (select unnest(c.present || c.justified || c.roster) from ipf_ebd_classes c where c.room_id in (select id from mine))), '[]'::jsonb),
    'classes', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'roomId', c.room_id, 'date', c.date, 'themeId', coalesce(c.theme_id, ''),
        'lesson', c.lesson, 'teacher', c.teacher, 'present', to_jsonb(c.present), 'visitors', c.visitors, 'visitorNames', c.visitor_names,
        'bibles', c.bibles, 'offering', c.offering, 'notes', c.notes, 'nCom', c.n_com, 'nNaoCom', c.n_naocom, 'nVisit', c.n_visit,
        'justified', to_jsonb(c.justified), 'reasons', c.reasons, 'roster', to_jsonb(c.roster),
        'updatedAt', ipf_iso(c.updated_at), 'updatedBy', c.updated_by) order by c.date, c.room_id) from ipf_ebd_classes c), '[]'::jsonb),
    'specials', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'date', x.date, 'title', x.title, 'speaker', x.speaker,
        'place', x.place, 'notes', x.notes, 'updatedBy', x.updated_by) order by x.date) from ipf_ebd_specials x), '[]'::jsonb),
    'awards', coalesce((select jsonb_agg(jsonb_build_object('id', a.id, 'title', a.title, 'prize', a.prize, 'startDate', a.start_date,
        'endDate', a.end_date, 'minPct', a.min_pct, 'topN', a.top_n, 'roomId', coalesce(a.room_id, ''), 'notes', a.notes,
        'updatedBy', a.updated_by) order by a.end_date desc) from ipf_ebd_awards a), '[]'::jsonb))
$$;

-- aniversário (MM-DD): dia/mês aceito como 'MM-DD' ou 'DD/MM'; vazio se inválido (29/02 vale)
create or replace function public.ipf_md_or_empty(v text) returns text
language plpgsql immutable set search_path = public as $$
declare m int; d int;
begin
  v := btrim(coalesce(v, ''));
  if v ~ '^\d{2}-\d{2}$' then m := substr(v, 1, 2)::int; d := substr(v, 4, 2)::int;
  elsif v ~ '^\d{1,2}/\d{1,2}$' then d := split_part(v, '/', 1)::int; m := split_part(v, '/', 2)::int;
  else return ''; end if;
  perform make_date(2000, m, d);
  return lpad(m::text, 2, '0') || '-' || lpad(d::text, 2, '0');
exception when others then return '';
end $$;

-- dia/mês do aniversário: da data de nascimento completa ou, sem ela, do campo birthday
create or replace function public.ipf_birthday_md(x public.ipf_people) returns text
language sql stable set search_path = public as $$
  select case when x.birth_date ~ '^\d{4}-\d{2}-\d{2}$' then substr(x.birth_date, 6, 5) else ipf_md_or_empty(x.birthday) end
$$;

-- Tela Início (igual para todos os logins): próximas programações, aniversariantes da semana,
-- presença na EBD e indicadores gerais. Só contagens e nomes: nenhum valor do financeiro e nenhum dado pessoal além do nome.
create or replace function public.ipf_home_json() returns jsonb
language sql stable set search_path = public as $$
  with hoje as (select (now() at time zone 'America/Sao_Paulo')::date as d),
  ano as (select to_char(d, 'YYYY') as y from hoje),
  prox as (
    select e.* from ipf_events e, hoje
     where e.date ~ '^\d{4}-\d{2}-\d{2}$' and e.date::date between hoje.d and hoje.d + 30
     order by e.date, e.time, e.id limit 8),
  niver as (
    select x.name, d.dia from ipf_people x, hoje,
      lateral (select ipf_birthday_md(x) as md) b,
      lateral (select make_date(extract(year from hoje.d)::int, substr(b.md, 1, 2)::int, 1) as m1) m,
      lateral (select (m.m1 + least(substr(b.md, 4, 2)::int,
                 extract(day from m.m1 + interval '1 month - 1 day')::int) - 1) as dia) d0,
      lateral (select case when d0.dia < hoje.d then (d0.dia + interval '1 year')::date else d0.dia end as dia) d
     where x.status not in ('ex_membro', 'falecido') and ipf_birthday_md(x) <> ''
       and d.dia between hoje.d and hoje.d + 6),
  ebd as (
    select c.date, sum(c.n_com + c.n_naocom + c.n_visit)::int as total, count(*)::int as salas
      from ipf_ebd_classes c group by c.date order by c.date desc limit 4)
  select jsonb_build_object(
    'upcoming', coalesce((select jsonb_agg(jsonb_build_object('id', e.id, 'title', e.title, 'date', e.date, 'time', e.time,
        'location', e.location, 'status', e.status, 'ministryName', ipf_ministry_name(e.ministry_id),
        'ministryColor', coalesce((select m.color from ipf_ministries m where m.id = e.ministry_id), ''))
        order by e.date, e.time, e.id) from prox e), '[]'::jsonb),
    'birthdays', coalesce((select jsonb_agg(jsonb_build_object('name', n.name, 'date', to_char(n.dia, 'YYYY-MM-DD')) order by n.dia, n.name)
        from niver n), '[]'::jsonb),
    'ebd', coalesce((select jsonb_agg(jsonb_build_object('date', b.date, 'total', b.total, 'rooms', b.salas) order by b.date) from ebd b), '[]'::jsonb),
    'stats', jsonb_build_object(
      'rol', (select count(*) from ipf_people where status in ('comungante', 'nao_comungante')),
      'com', (select count(*) from ipf_people where status = 'comungante'),
      'naoCom', (select count(*) from ipf_people where status = 'nao_comungante'),
      'newMembers', (select count(*) from ipf_people, ano where status in ('comungante', 'nao_comungante') and admission_date like ano.y || '-%'),
      'ebdStudents', (select count(*) from ipf_ebd_students s join ipf_ebd_rooms r on r.id = s.room_id where r.active),
      'ebdRooms', (select count(*) from ipf_ebd_rooms where active),
      'eventsYear', (select count(*) from ipf_events, ano where date like ano.y || '-%'),
      'eventsDone', (select count(*) from ipf_events, ano where date like ano.y || '-%' and status = 'Concluída'),
      'ministries', (select count(*) from ipf_ministries)))
$$;

create or replace function public.ipf_get_all(me public.ipf_users) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_object(
    'users', coalesce((select jsonb_agg(ipf_user_json(u, me.role = 'admin' or u.id = me.id) order by u.created_at, u.id) from ipf_users u), '[]'::jsonb),
    'ministries', case when (ipf_access(me) ->> 'programacoes')::int = 0 then '[]'::jsonb else coalesce((select jsonb_agg(jsonb_build_object('id', m.id, 'name', m.name, 'leader', m.leader, 'color', m.color,
                     'description', m.description) order by m.created_at, m.id) from ipf_ministries m), '[]'::jsonb) end,
    'events', case when (ipf_access(me) ->> 'programacoes')::int = 0 then '[]'::jsonb
                   else coalesce((select jsonb_agg(ipf_event_json(e) order by e.date, e.time, e.id) from ipf_events e), '[]'::jsonb) end,
    'people', case when (ipf_access(me) ->> 'membros')::int = 0 then '[]'::jsonb
                   else coalesce((select jsonb_agg(ipf_person_json(x) order by lower(x.name), x.id) from ipf_people x), '[]'::jsonb) end,
    'fin', case when (ipf_access(me) ->> 'financeiro')::int = 0 then null else ipf_fin_json() end,
    'ebd', case when (ipf_access(me) ->> 'ebd')::int = 0 then null else ipf_ebd_json(me) end,
    'home', ipf_home_json(),
    'alerts', case when me.role = 'admin' then
        coalesce((select jsonb_agg(ipf_log_json(l) order by l.at desc)
                  from (select * from ipf_log where alert order by at desc limit 200) l), '[]'::jsonb)
      else '[]'::jsonb end)
$$;

-- ----------------------------------------------------------------------------
-- REGISTRO DE AÇÕES E ALERTAS
-- ----------------------------------------------------------------------------
create or replace function public.ipf_person_status_names() returns jsonb
language sql immutable set search_path = public as $$
  select '{"comungante":"Comungante","nao_comungante":"Não comungante","rol_separado":"Rol separado","congregado":"Congregado",
           "visitante":"Visitante","ex_membro":"Ex-membro","falecido":"Falecido"}'::jsonb
$$;

create or replace function public.ipf_diff(before jsonb, after jsonb, keys text[]) returns text
language plpgsql stable set search_path = public as $$
declare
  labels constant jsonb := '{"name":"Nome","username":"Usuário","role":"Perfil","active":"Situação","email":"E-mail",
    "phone":"WhatsApp","leader":"Responsável","color":"Cor","title":"Título","ministryId":"Ministério","status":"Status",
    "date":"Data","time":"Horário","location":"Local","responsible":"Responsável","description":"Descrição",
    "responsibleEmail":"E-mail do responsável","responsiblePhone":"WhatsApp do responsável","createdBy":"Dono",
    "profiles":"Funções","sex":"Sexo","birthDate":"Nascimento","maritalStatus":"Estado civil",
    "weddingDate":"Casamento","mobile":"Celular","address":"Endereço","district":"Bairro","zip":"CEP","city":"Cidade",
    "family":"Família","societies":"Sociedades","offices":"Ofícios","ebdStudent":"Aluno da EBD","baptismDate":"Batismo",
    "baptismChurch":"Igreja do batismo","professionDate":"Profissão de fé","admissionDate":"Admissão",
    "admissionType":"Forma de admissão","originChurch":"Igreja de origem","notes":"Observações"}';
  k text; a text; b text; fa text; fb text; lbl text;
  out text[] := '{}';
begin
  foreach k in array keys loop
    a := coalesce(before ->> k, ''); b := coalesce(after ->> k, '');
    continue when a = b;
    lbl := coalesce(labels ->> k, k);
    fa := a; fb := b;
    if k = 'ministryId' then fa := ipf_ministry_name(a); fb := ipf_ministry_name(b); end if;
    if k = 'createdBy' then fa := ipf_username_of(a); fb := ipf_username_of(b); end if;
    if k = 'date' then fa := ipf_date_br(a); fb := ipf_date_br(b); end if;
    if k in ('birthDate', 'weddingDate', 'baptismDate', 'professionDate', 'admissionDate') then
      fa := ipf_date_br(a); fb := ipf_date_br(b);
    end if;
    if k = 'status' then
      fa := coalesce(ipf_person_status_names() ->> a, a); fb := coalesce(ipf_person_status_names() ->> b, b);
    end if;
    if k in ('societies', 'offices') then
      select coalesce(string_agg(x, ', '), '') into fa from jsonb_array_elements_text(coalesce(before -> k, '[]'::jsonb)) x;
      select coalesce(string_agg(x, ', '), '') into fb from jsonb_array_elements_text(coalesce(after -> k, '[]'::jsonb)) x;
    end if;
    if k = 'ebdStudent' then
      fa := case when a = 'true' then 'sim' else 'não' end; fb := case when b = 'true' then 'sim' else 'não' end;
    end if;
    if k = 'sex' then
      fa := case a when 'M' then 'Masculino' when 'F' then 'Feminino' else '' end;
      fb := case b when 'M' then 'Masculino' when 'F' then 'Feminino' else '' end;
    end if;
    if k = 'active' then
      fa := case when upper(a) = 'TRUE' then 'ativo' else 'inativo' end;
      fb := case when upper(b) = 'TRUE' then 'ativo' else 'inativo' end;
    end if;
    if k = 'role' then
      fa := case when a = 'admin' then 'Administrador' else 'Usuário' end;
      fb := case when b = 'admin' then 'Administrador' else 'Usuário' end;
    end if;
    if k = 'profiles' then
      select coalesce(string_agg(coalesce(ipf_profile_names() ->> x, x), ', '), '') into fa
        from jsonb_array_elements_text(coalesce(before -> k, '[]'::jsonb)) x;
      select coalesce(string_agg(coalesce(ipf_profile_names() ->> x, x), ', '), '') into fb
        from jsonb_array_elements_text(coalesce(after -> k, '[]'::jsonb)) x;
    end if;
    if k = 'description' and (length(a) > 60 or length(b) > 60) then
      out := out || (lbl || ' alterada');
      continue;
    end if;
    out := out || (lbl || ': ' || coalesce(nullif(fa, ''), '(vazio)') || ' → ' || coalesce(nullif(fb, ''), '(vazio)'));
  end loop;
  return array_to_string(out, ' | ');
end $$;

-- alert = alguém mexeu numa programação de outro login: os administradores recebem um e-mail
create or replace function public.ipf_log_add(me public.ipf_users, p_action text, p_entity text, p_entity_id text,
  p_title text, p_owner text, p_details text, p_alert boolean default false) returns void
language plpgsql set search_path = public as $$
declare
  e_id text := 'l-' || left(replace(gen_random_uuid()::text, '-', ''), 12);
  who text := coalesce(nullif(me.name, ''), me.username, '');
  verb text := case when p_action = 'excluiu' then 'EXCLUIU' else 'ALTEROU' end;
  dest text[];
begin
  insert into ipf_log (id, user_id, username, action, entity, entity_id, title, owner, details, alert)
  values (e_id, coalesce(me.id, ''), coalesce(me.username, ''), p_action, p_entity, coalesce(p_entity_id, ''),
          coalesce(p_title, ''), coalesce(p_owner, ''), left(coalesce(p_details, ''), 1500), coalesce(p_alert, false));
  if not coalesce(p_alert, false) then return; end if;

  select array_agg(email) into dest from ipf_users
   where role = 'admin' and active and id <> coalesce(me.id, '') and ipf_is_email(email);
  if dest is null then return; end if;
  insert into ipf_outbox (to_emails, subject, body) values (
    dest,
    '[IP Filadélfia] ' || who || ' ' || lower(verb) || ' uma programação de ' || coalesce(p_owner, ''),
    who || ' (' || coalesce(me.username, '') || ') ' || verb || ' a programação "' || coalesce(p_title, '') ||
      '", cadastrada por ' || coalesce(p_owner, '') || '.' || E'\n\nDetalhes:\n' ||
      replace(coalesce(p_details, ''), ' | ', E'\n') || E'\n\nQuando: ' ||
      to_char(now() at time zone 'America/Sao_Paulo', 'DD/MM/YYYY HH24:MI') ||
      E'\nVeja o histórico completo em Registro de ações, no sistema.');
end $$;

create or replace function public.ipf_get_log(lim int default 1000) returns jsonb
language sql stable set search_path = public as $$
  select coalesce(jsonb_agg(ipf_log_json(l) order by l.at desc), '[]'::jsonb)
  from (select * from ipf_log order by at desc limit lim) l
$$;

create or replace function public.ipf_notify_status() returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_object(
    'reminders', coalesce((select value::timestamptz > now() - interval '30 minutes' from ipf_settings
                           where key = 'carteiro_last_run' and value <> ''), false),
    'whatsapp', coalesce((select value from ipf_settings where key = 'whatsapp_provider'), ''),
    'adminsWithEmail', (select count(*) from ipf_users where role = 'admin' and active and ipf_is_email(email)),
    'admins', (select count(*) from ipf_users where role = 'admin' and active))
$$;

-- ----------------------------------------------------------------------------
-- AUTENTICAÇÃO
-- ----------------------------------------------------------------------------
create or replace function public.ipf_login(p jsonb) returns jsonb
language plpgsql set search_path = public as $$
declare
  uname text := lower(ipf_str(p, 'username'));
  pass text := coalesce(p ->> 'password', '');
  f ipf_login_fails;
  u ipf_users;
  ghost ipf_users;
  tok uuid;
begin
  if uname = '' or pass = '' then
    return jsonb_build_object('ok', false, 'error', 'Informe usuário e senha.', 'code', 'ERROR');
  end if;
  select * into f from ipf_login_fails where username = uname;
  if found and f.fails >= 5 and f.last_at > now() - interval '5 minutes' then
    return jsonb_build_object('ok', false, 'error', 'Muitas tentativas. Aguarde 5 minutos e tente novamente.', 'code', 'ERROR');
  end if;

  select * into u from ipf_users where lower(username) = uname;
  if not found or not u.active or not ipf_check_password(pass, u.password_hash) then
    insert into ipf_login_fails (username, fails, last_at) values (uname, 1, now())
    on conflict (username) do update
      set fails = case when ipf_login_fails.last_at < now() - interval '5 minutes' then 1 else ipf_login_fails.fails + 1 end,
          last_at = now();
    ghost.id := ''; ghost.username := uname;
    perform ipf_log_add(ghost, 'login_falhou', 'sessão', '', '', '', 'Usuário ou senha incorretos.');
    return jsonb_build_object('ok', false, 'error', 'Usuário ou senha incorretos.', 'code', 'ERROR');
  end if;

  delete from ipf_login_fails where username = uname;
  -- converte a senha antiga (SHA-256) para bcrypt no primeiro login certo
  if u.password_hash like 'sha256:%' then
    update ipf_users set password_hash = ipf_hash(pass) where id = u.id returning * into u;
  end if;
  delete from ipf_sessions where expires_at < now();
  insert into ipf_sessions (user_id, expires_at) values (u.id, now() + interval '7 days') returning token into tok;
  perform ipf_log_add(u, 'login', 'sessão', '', '', '', '');
  return jsonb_build_object('ok', true, 'token', tok, 'me', ipf_user_json(u, true), 'data', ipf_get_all(u));
end $$;

create or replace function public.ipf_auth(p_token text) returns public.ipf_users
language plpgsql set search_path = public as $$
declare u ipf_users;
begin
  if coalesce(p_token, '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    perform ipf_fail('Sessão expirada. Entre novamente.', 'AUTH');
  end if;
  select users.* into u from ipf_sessions s join ipf_users users on users.id = s.user_id
   where s.token = p_token::uuid and s.expires_at > now();
  if not found then perform ipf_fail('Sessão expirada. Entre novamente.', 'AUTH'); end if;
  if not u.active then perform ipf_fail('Usuário inativo ou removido.', 'AUTH'); end if;
  return u;
end $$;

create or replace function public.ipf_require_admin(me public.ipf_users) returns void
language plpgsql set search_path = public as $$
begin
  if me.role <> 'admin' then perform ipf_fail('Apenas administradores podem fazer isso.', 'FORBIDDEN'); end if;
end $$;

-- ----------------------------------------------------------------------------
-- PROGRAMAÇÕES
-- ----------------------------------------------------------------------------
create or replace function public.ipf_upsert_event(p jsonb, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare
  v_title text := ipf_str(p, 'title', 120);
  v_ministry text := ipf_str(p, 'ministryId');
  v_status text := case when p ->> 'status' in ('Pendente', 'Em andamento', 'Concluída') then p ->> 'status' else 'Pendente' end;
  v_date text := ipf_str(p, 'date');
  v_time text := ipf_str(p, 'time');
  v_location text := ipf_str(p, 'location', 120);
  v_resp text := ipf_str(p, 'responsible', 120);
  v_desc text := ipf_str(p, 'description', 2000);
  v_email text := ipf_str(p, 'responsibleEmail', 120);
  v_phone text := ipf_str(p, 'responsiblePhone', 30);
  v_id text := ipf_valid_id(p ->> 'id', 'e');
  ex ipf_events; nw ipf_events;
  is_new boolean;
  v_owner text; v_created_by text; changes text; only_status boolean;
  keys constant text[] := array['title','ministryId','status','date','time','location','responsible','description',
                                'responsibleEmail','responsiblePhone','createdBy'];
begin
  if v_title = '' or v_date = '' or v_time = '' or v_location = '' or v_resp = '' then
    perform ipf_fail('Preencha todos os campos obrigatórios.');
  end if;
  if v_date !~ '^\d{4}-\d{2}-\d{2}$' then perform ipf_fail('Data inválida.'); end if;
  if v_time !~ '^\d{2}:\d{2}$' then perform ipf_fail('Horário inválido.'); end if;
  if v_email <> '' and not ipf_is_email(v_email) then perform ipf_fail('E-mail do responsável inválido.'); end if;
  if v_phone <> '' and ipf_phone_digits(v_phone) = '' then perform ipf_fail('WhatsApp do responsável inválido. Use DDD + número.'); end if;

  select * into ex from ipf_events where id = v_id for update;
  is_new := not found;
  v_owner := case when is_new then me.id else ex.created_by end;
  if not is_new and me.role <> 'admin' and v_owner <> me.id then
    perform ipf_fail('Você só pode alterar as programações cadastradas por você.', 'FORBIDDEN');
  end if;
  -- o administrador pode transferir a programação para outro login
  v_created_by := v_owner;
  if me.role = 'admin' and ipf_str(p, 'createdBy') <> '' and exists (select 1 from ipf_users where id = p ->> 'createdBy') then
    v_created_by := p ->> 'createdBy';
  end if;

  insert into ipf_events as e (id, title, ministry_id, status, date, time, location, responsible, description,
                               responsible_email, responsible_phone, created_by, created_at, updated_at, updated_by)
  values (v_id, v_title, v_ministry, v_status, v_date, v_time, v_location, v_resp, v_desc,
          v_email, v_phone, v_created_by, now(), now(), me.username)
  on conflict (id) do update set
    title = excluded.title, ministry_id = excluded.ministry_id, status = excluded.status, date = excluded.date,
    time = excluded.time, location = excluded.location, responsible = excluded.responsible,
    description = excluded.description, responsible_email = excluded.responsible_email,
    responsible_phone = excluded.responsible_phone, created_by = excluded.created_by,
    updated_at = now(), updated_by = excluded.updated_by,
    -- mudou data ou horário: o lembrete volta a valer para a nova data
    reminder_sent_at = case when e.date <> excluded.date or e.time <> excluded.time then null else e.reminder_sent_at end
  returning * into nw;

  if is_new then
    perform ipf_log_add(me, 'criou', 'programação', v_id, v_title, ipf_username_of(v_created_by),
                        ipf_date_br(v_date) || ' ' || v_time);
    return;
  end if;
  changes := ipf_diff(ipf_event_json(ex), ipf_event_json(nw), keys);
  if changes = '' then return; end if;
  only_status := ipf_diff(ipf_event_json(ex), ipf_event_json(nw), array_remove(keys, 'status')) = '';
  perform ipf_log_add(me, case when only_status then 'mudou_status' else 'editou' end, 'programação', v_id, v_title,
                      ipf_username_of(v_owner), changes, v_owner <> '' and v_owner <> me.id);
end $$;

create or replace function public.ipf_delete_event(v_id text, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare ex ipf_events;
begin
  select * into ex from ipf_events where id = v_id for update;
  if not found then return; end if;
  if me.role <> 'admin' and ex.created_by <> me.id then
    perform ipf_fail('Você só pode excluir as programações cadastradas por você.', 'FORBIDDEN');
  end if;
  delete from ipf_events where id = v_id;
  perform ipf_log_add(me, 'excluiu', 'programação', v_id, ex.title, ipf_username_of(ex.created_by),
    ipf_date_br(ex.date) || ' ' || ex.time || ' · ' || ex.location, ex.created_by <> '' and ex.created_by <> me.id);
end $$;

-- ----------------------------------------------------------------------------
-- MINISTÉRIOS
-- ----------------------------------------------------------------------------
create or replace function public.ipf_norm(s text) returns text
language sql immutable set search_path = public as $$
  select lower(translate(btrim(coalesce(s, '')),
    'áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ',
    'aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCN'))
$$;

create or replace function public.ipf_upsert_ministry(p jsonb, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare
  v_name text := ipf_str(p, 'name', 60);
  v_leader text := ipf_str(p, 'leader', 120);
  v_color text := case when coalesce(p ->> 'color', '') ~* '^#[0-9a-f]{6}$' then p ->> 'color' else '#4f46e5' end;
  v_desc text := ipf_str(p, 'description', 2000);
  v_id text := ipf_valid_id(p ->> 'id', 'm');
  ex ipf_ministries; changes text;
begin
  if v_name = '' or v_leader = '' then perform ipf_fail('Preencha todos os campos obrigatórios.'); end if;
  if exists (select 1 from ipf_ministries where id <> v_id and ipf_norm(name) = ipf_norm(v_name)) then
    perform ipf_fail('Já existe um ministério com esse nome.');
  end if;
  select * into ex from ipf_ministries where id = v_id for update;
  if found then
    perform ipf_require_admin(me);   -- todos cadastram; só administradores alteram
    update ipf_ministries set name = v_name, leader = v_leader, color = v_color, description = v_desc, updated_at = now()
     where id = v_id;
    changes := ipf_diff(jsonb_build_object('name', ex.name, 'leader', ex.leader, 'color', ex.color, 'description', ex.description),
                        jsonb_build_object('name', v_name, 'leader', v_leader, 'color', v_color, 'description', v_desc),
                        array['name','leader','color','description']);
    if changes <> '' then perform ipf_log_add(me, 'editou', 'ministério', v_id, v_name, '', changes); end if;
  else
    insert into ipf_ministries (id, name, leader, color, description) values (v_id, v_name, v_leader, v_color, v_desc);
    perform ipf_log_add(me, 'criou', 'ministério', v_id, v_name, '', '');
  end if;
end $$;

create or replace function public.ipf_delete_ministry(v_id text, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare ex ipf_ministries; n int;
begin
  perform ipf_require_admin(me);
  select * into ex from ipf_ministries where id = v_id;
  if not found then return; end if;
  delete from ipf_ministries where id = v_id;
  update ipf_events set ministry_id = '' where ministry_id = v_id;
  get diagnostics n = row_count;
  perform ipf_log_add(me, 'excluiu', 'ministério', v_id, ex.name, '',
    case when n > 0 then n || ' programação(ões) ficaram sem ministério' else '' end);
end $$;

-- ----------------------------------------------------------------------------
-- USUÁRIOS
-- ----------------------------------------------------------------------------
create or replace function public.ipf_upsert_user(p jsonb, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare
  v_name text := ipf_str(p, 'name', 80);
  v_username text := ipf_str(p, 'username', 40);
  v_role text := case when p ->> 'role' = 'admin' then 'admin' else 'user' end;
  v_active boolean := coalesce(p -> 'active', 'true'::jsonb) <> 'false'::jsonb;
  v_email text := ipf_str(p, 'email', 120);
  v_phone text := ipf_str(p, 'phone', 30);
  v_profiles text[] := ipf_clean_profiles(p -> 'profiles');
  v_id text := ipf_valid_id(p ->> 'id', 'u');
  ex ipf_users; nw ipf_users; changes text;
begin
  if v_name = '' or v_username = '' then perform ipf_fail('Preencha todos os campos obrigatórios.'); end if;
  if v_username !~ '^[a-zA-Z0-9._-]{2,}$' then perform ipf_fail('Usuário deve ter ao menos 2 caracteres, sem espaços ou acentos.'); end if;
  if v_email <> '' and not ipf_is_email(v_email) then perform ipf_fail('E-mail inválido.'); end if;
  if v_phone <> '' and ipf_phone_digits(v_phone) = '' then perform ipf_fail('WhatsApp inválido. Use DDD + número.'); end if;
  if exists (select 1 from ipf_users where id <> v_id and lower(username) = lower(v_username)) then
    perform ipf_fail('Esse nome de usuário já está em uso.');
  end if;

  select * into ex from ipf_users where id = v_id for update;
  if found then
    if ex.id = me.id and (not v_active or v_role <> 'admin') then
      perform ipf_fail('Você não pode remover o seu próprio acesso de administrador.');
    end if;
    if ex.role = 'admin' and (v_role <> 'admin' or not v_active)
       and not exists (select 1 from ipf_users where role = 'admin' and active and id <> v_id) then
      perform ipf_fail('É necessário manter ao menos um administrador ativo.');
    end if;
    -- quem ainda usa a tela antiga não manda 'profiles': mantém as funções que já existem
    if not (p ? 'profiles') then v_profiles := ex.profiles; end if;
    update ipf_users set name = v_name, username = v_username, role = v_role, active = v_active, email = v_email, phone = v_phone,
           profiles = v_profiles
     where id = v_id returning * into nw;
    changes := ipf_diff(ipf_user_json(ex, true), ipf_user_json(nw, true), array['name','username','role','active','email','phone','profiles']);
    if changes <> '' then perform ipf_log_add(me, 'editou', 'usuário', v_id, v_name || ' (' || v_username || ')', '', changes); end if;
  else
    perform ipf_min_password(p ->> 'password');
    insert into ipf_users (id, name, username, role, active, password_hash, email, phone, profiles)
    values (v_id, v_name, v_username, v_role, v_active, ipf_hash(p ->> 'password'), v_email, v_phone, v_profiles);
    perform ipf_log_add(me, 'criou', 'usuário', v_id, v_name || ' (' || v_username || ')', '',
                        case when v_role = 'admin' then 'Administrador' else 'Usuário' end);
  end if;
end $$;

create or replace function public.ipf_delete_user(v_id text, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare u ipf_users;
begin
  if v_id = me.id then perform ipf_fail('Você não pode excluir o seu próprio usuário.'); end if;
  select * into u from ipf_users where id = v_id;
  if not found then return; end if;
  if u.role = 'admin' and not exists (select 1 from ipf_users where role = 'admin' and active and id <> v_id) then
    perform ipf_fail('É necessário manter ao menos um administrador ativo.');
  end if;
  delete from ipf_users where id = v_id;
  delete from ipf_sessions where user_id = v_id;
  perform ipf_log_add(me, 'excluiu', 'usuário', v_id, u.name || ' (' || u.username || ')', '', '');
end $$;

create or replace function public.ipf_set_password(v_id text, pass text, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare u ipf_users;
begin
  perform ipf_min_password(pass);
  update ipf_users set password_hash = ipf_hash(pass) where id = v_id returning * into u;
  if not found then perform ipf_fail('Usuário não encontrado.'); end if;
  perform ipf_log_add(me, 'senha', 'usuário', v_id, u.name || ' (' || u.username || ')', '',
                      case when v_id = me.id then 'Trocou a própria senha' else 'Redefiniu a senha' end);
end $$;

-- ----------------------------------------------------------------------------
-- IMPORTAÇÃO DE BACKUP (substitui tudo)
-- ----------------------------------------------------------------------------
create or replace function public.ipf_import_all(p jsonb, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare n_u int; n_m int; n_e int;
begin
  if jsonb_typeof(p -> 'users') <> 'array' or jsonb_typeof(p -> 'ministries') <> 'array' or jsonb_typeof(p -> 'events') <> 'array' then
    perform ipf_fail('Backup inválido.');
  end if;

  create temp table ipf_tmp_users on commit drop as
  select ipf_valid_id(u ->> 'id', 'u') as id, ipf_str(u, 'name', 80) as name, ipf_str(u, 'username', 40) as username,
         case when u ->> 'role' = 'admin' then 'admin' else 'user' end as role,
         not (coalesce(u ->> 'active', '') in ('false', 'FALSE')) as active,
         case when coalesce(u ->> 'passwordHash', '') like 'sha256:%' or coalesce(u ->> 'passwordHash', '') like '$2%' then u ->> 'passwordHash'
              when coalesce(u ->> 'password', '') <> '' then ipf_hash(u ->> 'password')
              else coalesce(old.password_hash, '') end as password_hash,
         coalesce(old.created_at, now()) as created_at,
         left(coalesce(nullif(ipf_str(u, 'email'), ''), old.email, ''), 120) as email,
         left(coalesce(nullif(ipf_str(u, 'phone'), ''), old.phone, ''), 30) as phone,
         case when u ? 'profiles' then ipf_clean_profiles(u -> 'profiles') else coalesce(old.profiles, '{}') end as profiles,
         old.privacy_accepted_at
    from jsonb_array_elements(p -> 'users') u
    left join ipf_users old on old.id = u ->> 'id'
   where ipf_str(u, 'name') <> '' and ipf_str(u, 'username') <> '';

  if not exists (select 1 from ipf_tmp_users where role = 'admin' and active and password_hash <> '') then
    perform ipf_fail('O backup não possui nenhum administrador ativo com senha.');
  end if;

  delete from ipf_users;
  insert into ipf_users (id, name, username, role, active, password_hash, created_at, email, phone, profiles, privacy_accepted_at)
  select distinct on (lower(username)) id, name, username, role, active, password_hash, created_at, email, phone, profiles, privacy_accepted_at
    from ipf_tmp_users order by lower(username)
  on conflict (id) do nothing;
  get diagnostics n_u = row_count;

  delete from ipf_ministries;
  insert into ipf_ministries (id, name, leader, color, description)
  select ipf_valid_id(m ->> 'id', 'm'), ipf_str(m, 'name', 60), ipf_str(m, 'leader', 120),
         case when coalesce(m ->> 'color', '') ~* '^#[0-9a-f]{6}$' then m ->> 'color' else '#4f46e5' end,
         ipf_str(m, 'description', 2000)
    from jsonb_array_elements(p -> 'ministries') m
   where ipf_str(m, 'name') <> ''
  on conflict (id) do nothing;
  get diagnostics n_m = row_count;

  delete from ipf_events;
  insert into ipf_events (id, title, ministry_id, status, date, time, location, responsible, description,
                          updated_by, created_by, responsible_email, responsible_phone, reminder_sent_at)
  select ipf_valid_id(e ->> 'id', 'e'), ipf_str(e, 'title', 120), ipf_str(e, 'ministryId'),
         case when e ->> 'status' in ('Pendente', 'Em andamento', 'Concluída') then e ->> 'status' else 'Pendente' end,
         ipf_str(e, 'date'), ipf_str(e, 'time'), ipf_str(e, 'location', 120), ipf_str(e, 'responsible', 120),
         ipf_str(e, 'description', 2000), 'importação', ipf_str(e, 'createdBy'),
         ipf_str(e, 'responsibleEmail', 120), ipf_str(e, 'responsiblePhone', 30),
         case when ipf_str(e, 'reminderSentAt') ~ '^\d{4}-\d{2}-\d{2}T' then (e ->> 'reminderSentAt')::timestamptz end
    from jsonb_array_elements(p -> 'events') e
   where ipf_str(e, 'title') <> ''
  on conflict (id) do nothing;
  get diagnostics n_e = row_count;

  perform ipf_log_add(me, 'importou', 'backup', '', 'Backup', '',
    n_e || ' programações, ' || n_m || ' ministérios, ' || n_u || ' usuários');
end $$;

-- ----------------------------------------------------------------------------
-- MEMBROS (etapa 2): só quem edita o módulo Membros chega aqui (Secretário do Conselho e gestor)
-- ----------------------------------------------------------------------------
create or replace function public.ipf_date_or_empty(v text) returns text
language sql immutable set search_path = public as $$
  select case when coalesce(v, '') ~ '^\d{4}-\d{2}-\d{2}$' then v else '' end
$$;

create or replace function public.ipf_clean_list(v jsonb, allowed text[]) returns text[]
language sql immutable set search_path = public as $$
  select coalesce(array_agg(distinct x order by x), '{}')
    from jsonb_array_elements_text(case when jsonb_typeof(v) = 'array' then v else '[]'::jsonb end) x
   where x = any(allowed)
$$;

-- monta uma linha de ipf_people a partir do JSON do site (sem gravar)
create or replace function public.ipf_person_from(p jsonb, v_id text) returns public.ipf_people
language plpgsql set search_path = public as $$
declare x ipf_people;
begin
  x.id := v_id;
  x.name := ipf_str(p, 'name', 120);
  x.sex := case when p ->> 'sex' in ('M', 'F') then p ->> 'sex' else '' end;
  x.birth_date := ipf_date_or_empty(p ->> 'birthDate');
  x.birthday := case when x.birth_date <> '' then substr(x.birth_date, 6, 5) else ipf_md_or_empty(p ->> 'birthday') end;
  x.marital_status := ipf_str(p, 'maritalStatus', 30);
  x.wedding_date := ipf_date_or_empty(p ->> 'weddingDate');
  x.status := case when p ->> 'status' in ('comungante','nao_comungante','rol_separado','congregado','visitante','ex_membro','falecido')
                   then p ->> 'status' else 'comungante' end;
  x.mobile := ipf_str(p, 'mobile', 30);
  x.phone := ipf_str(p, 'phone', 30);
  x.email := lower(ipf_str(p, 'email', 120));
  x.address := ipf_str(p, 'address', 200);
  x.district := ipf_str(p, 'district', 80);
  x.zip := ipf_str(p, 'zip', 12);
  x.city := ipf_str(p, 'city', 80);
  x.family := ipf_str(p, 'family', 80);
  x.societies := ipf_clean_list(p -> 'societies', array['UCP','UPA','UMP','SAF','UPH']);
  x.offices := ipf_clean_list(p -> 'offices', array['pastor','presbitero','diacono','evangelista','missionario','candidato']);
  x.ebd_student := coalesce(p -> 'ebdStudent', 'false'::jsonb) = 'true'::jsonb;
  x.baptism_date := ipf_date_or_empty(p ->> 'baptismDate');
  x.baptism_church := ipf_str(p, 'baptismChurch', 120);
  x.profession_date := ipf_date_or_empty(p ->> 'professionDate');
  x.admission_date := ipf_date_or_empty(p ->> 'admissionDate');
  x.admission_type := ipf_str(p, 'admissionType', 60);
  x.origin_church := ipf_str(p, 'originChurch', 120);
  x.notes := ipf_str(p, 'notes', 2000);
  if x.name = '' then perform ipf_fail('Informe o nome da pessoa.'); end if;
  if x.email <> '' and not ipf_is_email(x.email) then perform ipf_fail('E-mail inválido: ' || x.email); end if;
  return x;
end $$;

create or replace function public.ipf_upsert_person(p jsonb, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare
  v_id text := ipf_valid_id(p ->> 'id', 'p');
  x ipf_people; ex ipf_people; nw ipf_people; changes text;
  v_consent boolean := coalesce(p -> 'consent', 'false'::jsonb) = 'true'::jsonb;
begin
  x := ipf_person_from(p, v_id);
  select * into ex from ipf_people where id = v_id for update;
  -- entrar ou sair do Rol Separado é uma movimentação com data (ação movePerson), não uma simples edição
  if found and (ex.status = 'rol_separado') <> (x.status = 'rol_separado') then
    perform ipf_fail('Para mover para o Rol Separado ou tirar dele, use a movimentação (com data) na aba Rol Separado.');
  end if;
  if found then
    update ipf_people set name = x.name, sex = x.sex, birth_date = x.birth_date,
      -- telas antigas não mandam 'birthday': nesse caso mantém o que já estava gravado
      birthday = case when x.birthday <> '' or p ? 'birthday' then x.birthday else ex.birthday end, marital_status = x.marital_status,
      wedding_date = x.wedding_date, status = x.status, mobile = x.mobile, phone = x.phone, email = x.email,
      address = x.address, district = x.district, zip = x.zip, city = x.city, family = x.family,
      societies = x.societies, offices = x.offices, ebd_student = x.ebd_student, baptism_date = x.baptism_date,
      baptism_church = x.baptism_church, profession_date = x.profession_date, admission_date = x.admission_date,
      admission_type = x.admission_type, origin_church = x.origin_church, notes = x.notes,
      consent_at = case when v_consent then coalesce(ex.consent_at, now()) else null end,
      updated_at = now(), updated_by = me.username
     where id = v_id returning * into nw;
    changes := ipf_diff(ipf_person_json(ex), ipf_person_json(nw),
      array['name','sex','birthDate','birthday','maritalStatus','weddingDate','status','mobile','phone','email','address','district',
            'zip','city','family','societies','offices','ebdStudent','baptismDate','baptismChurch','professionDate',
            'admissionDate','admissionType','originChurch','notes']);
    if (ex.consent_at is null) <> (nw.consent_at is null) then
      changes := concat_ws(' | ', nullif(changes, ''), case when nw.consent_at is null then 'Consentimento LGPD retirado' else 'Consentimento LGPD registrado' end);
    end if;
    if coalesce(changes, '') <> '' then perform ipf_log_add(me, 'editou', 'membro', v_id, x.name, '', changes); end if;
  else
    insert into ipf_people (id, name, sex, birth_date, birthday, marital_status, wedding_date, status, mobile, phone, email, address,
      district, zip, city, family, societies, offices, ebd_student, baptism_date, baptism_church, profession_date,
      admission_date, admission_type, origin_church, notes, consent_at, updated_by)
    values (v_id, x.name, x.sex, x.birth_date, x.birthday, x.marital_status, x.wedding_date, x.status, x.mobile, x.phone, x.email,
      x.address, x.district, x.zip, x.city, x.family, x.societies, x.offices, x.ebd_student, x.baptism_date,
      x.baptism_church, x.profession_date, x.admission_date, x.admission_type, x.origin_church, x.notes,
      case when v_consent then now() end, me.username);
    perform ipf_log_add(me, 'criou', 'membro', v_id, x.name, '', '');
  end if;
end $$;

create or replace function public.ipf_delete_person(v_id text, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare ex ipf_people;
begin
  select * into ex from ipf_people where id = v_id;
  if not found then return; end if;
  delete from ipf_people where id = v_id;
  perform ipf_log_add(me, 'excluiu', 'membro', v_id, ex.name, '', '');
end $$;

-- movimentação do rol com data: muda a situação da pessoa e guarda o histórico (data, ata e motivo)
create or replace function public.ipf_move_person(p jsonb, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare
  ex ipf_people;
  v_to text := ipf_str(p, 'to');
  v_date text := ipf_date_or_empty(p ->> 'date');
  v_ata text := ipf_str(p, 'ata', 120);
  v_reason text := ipf_str(p, 'reason', 1000);
  names jsonb := ipf_person_status_names();
begin
  select * into ex from ipf_people where id = ipf_str(p, 'id') for update;
  if not found then perform ipf_fail('Pessoa não encontrada.'); end if;
  if not names ? v_to then perform ipf_fail('Situação inválida.'); end if;
  if v_date = '' then perform ipf_fail('Informe a data da movimentação.'); end if;
  if v_date > to_char((now() at time zone 'America/Sao_Paulo')::date, 'YYYY-MM-DD') then
    perform ipf_fail('A data da movimentação não pode ser no futuro.');
  end if;
  -- mesma situação só vale para registrar a data de quem já estava no Rol Separado sem data
  if v_to = ex.status and v_to <> 'rol_separado' then perform ipf_fail('A pessoa já está nessa situação.'); end if;
  insert into ipf_person_moves (id, person_id, date, from_status, to_status, ata, reason, created_by)
  values ('m-' || left(replace(gen_random_uuid()::text, '-', ''), 12), ex.id, v_date,
          case when v_to = ex.status then '' else ex.status end, v_to, v_ata, v_reason, me.username);
  update ipf_people set status = v_to, updated_at = now(), updated_by = me.username where id = ex.id;
  perform ipf_log_add(me, 'movimentou', 'membro', ex.id, ex.name, '',
    concat_ws(' | ',
      case when v_to = ex.status then 'Data do Rol Separado registrada: ' || to_char(v_date::date, 'DD/MM/YYYY')
           else (names ->> ex.status) || ' → ' || (names ->> v_to) || ' em ' || to_char(v_date::date, 'DD/MM/YYYY') end,
      nullif('Ata: ' || v_ata, 'Ata: '), nullif('Motivo: ' || v_reason, 'Motivo: ')));
end $$;

-- corrige um lançamento errado do histórico (não muda a situação atual da pessoa)
create or replace function public.ipf_delete_person_move(v_id text, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare m ipf_person_moves; nm text;
begin
  delete from ipf_person_moves where id = v_id returning * into m;
  if m.id is null then return; end if;
  select name into nm from ipf_people where id = m.person_id;
  perform ipf_log_add(me, 'excluiu', 'membro', m.person_id, coalesce(nm, ''), '',
    'Movimentação de ' || to_char(m.date::date, 'DD/MM/YYYY') || ' apagada (' ||
    coalesce(ipf_person_status_names() ->> nullif(m.from_status, ''), 'registro') || ' → ' || (ipf_person_status_names() ->> m.to_status) || ')');
end $$;

-- importação em lote (planilha): cadastra quem ainda não está no rol (mesmo nome, sem acentos) e,
-- para quem já está, só preenche os campos que estão vazios (nunca apaga nem troca o que já foi digitado)
create or replace function public.ipf_import_people(p jsonb, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare r jsonb; x ipf_people; ex ipf_people; n_new int := 0; n_upd int := 0; n_same int := 0;
begin
  if jsonb_typeof(p -> 'people') <> 'array' then perform ipf_fail('Planilha inválida.'); end if;
  if jsonb_array_length(p -> 'people') > 2000 then perform ipf_fail('Planilha grande demais (máximo de 2000 linhas).'); end if;
  for r in select * from jsonb_array_elements(p -> 'people') loop
    if jsonb_typeof(r) <> 'object' or ipf_str(r, 'name') = '' then continue; end if;
    x := ipf_person_from(r - 'id', 'p-' || left(replace(gen_random_uuid()::text, '-', ''), 12));
    select * into ex from ipf_people where ipf_norm(name) = ipf_norm(x.name) order by created_at limit 1 for update;
    if not found then
      x.created_at := now(); x.updated_at := now(); x.updated_by := me.username;
      insert into ipf_people select x.*;
      n_new := n_new + 1;
      continue;
    end if;
    update ipf_people set
      sex = case when sex = '' then x.sex else sex end,
      birth_date = case when birth_date = '' then x.birth_date else birth_date end,
      birthday = case when birth_date = '' and x.birth_date <> '' then x.birthday
                      when birthday = '' then x.birthday else birthday end,
      marital_status = case when marital_status = '' then x.marital_status else marital_status end,
      wedding_date = case when wedding_date = '' then x.wedding_date else wedding_date end,
      mobile = case when mobile = '' then x.mobile else mobile end,
      phone = case when phone = '' then x.phone else phone end,
      email = case when email = '' then x.email else email end,
      address = case when address = '' then x.address else address end,
      district = case when district = '' then x.district else district end,
      zip = case when zip = '' then x.zip else zip end,
      city = case when city = '' then x.city else city end,
      family = case when family = '' then x.family else family end,
      societies = case when cardinality(societies) = 0 then x.societies else societies end,
      offices = case when cardinality(offices) = 0 then x.offices else offices end,
      baptism_date = case when baptism_date = '' then x.baptism_date else baptism_date end,
      baptism_church = case when baptism_church = '' then x.baptism_church else baptism_church end,
      profession_date = case when profession_date = '' then x.profession_date else profession_date end,
      admission_date = case when admission_date = '' then x.admission_date else admission_date end,
      admission_type = case when admission_type = '' then x.admission_type else admission_type end,
      origin_church = case when origin_church = '' then x.origin_church else origin_church end,
      notes = case when notes = '' then x.notes else notes end
     where id = ex.id
       and (   (sex = '' and x.sex <> '') or (birth_date = '' and x.birth_date <> '') or (birthday = '' and x.birthday <> '')
            or (marital_status = '' and x.marital_status <> '') or (wedding_date = '' and x.wedding_date <> '')
            or (mobile = '' and x.mobile <> '') or (phone = '' and x.phone <> '') or (email = '' and x.email <> '')
            or (address = '' and x.address <> '') or (district = '' and x.district <> '') or (zip = '' and x.zip <> '')
            or (city = '' and x.city <> '') or (family = '' and x.family <> '')
            or (cardinality(societies) = 0 and cardinality(x.societies) > 0)
            or (cardinality(offices) = 0 and cardinality(x.offices) > 0)
            or (baptism_date = '' and x.baptism_date <> '') or (baptism_church = '' and x.baptism_church <> '')
            or (profession_date = '' and x.profession_date <> '') or (admission_date = '' and x.admission_date <> '')
            or (admission_type = '' and x.admission_type <> '') or (origin_church = '' and x.origin_church <> '')
            or (notes = '' and x.notes <> ''));
    if found then
      update ipf_people set updated_at = now(), updated_by = me.username where id = ex.id;
      n_upd := n_upd + 1;
    else
      n_same := n_same + 1;
    end if;
  end loop;
  perform ipf_log_add(me, 'importou', 'membro', '', 'Rol de membros', '',
    concat_ws(', ', n_new || ' pessoa(s) cadastrada(s)',
              case when n_upd > 0 then n_upd || ' cadastro(s) completado(s)' end,
              case when n_same > 0 then n_same || ' sem novidade' end));
end $$;

-- ----------------------------------------------------------------------------
-- FINANCEIRO (etapa 3): só o tesoureiro e o gestor lançam; o Conselho consulta
-- ----------------------------------------------------------------------------
create or replace function public.ipf_money(v jsonb) returns numeric
language plpgsql immutable set search_path = public as $$
declare n numeric;
begin
  if v is null or jsonb_typeof(v) not in ('number', 'string') then return null; end if;
  begin n := round((v #>> '{}')::numeric, 2); exception when others then return null; end;
  return n;
end $$;

create or replace function public.ipf_fin_entry_from(p jsonb, v_id text) returns public.ipf_fin_entries
language plpgsql set search_path = public as $$
declare x ipf_fin_entries; cat ipf_fin_categories;
begin
  x.id := v_id;
  x.date := ipf_date_or_empty(p ->> 'date');
  x.kind := case when p ->> 'kind' in ('receita','despesa','transferencia') then p ->> 'kind' end;
  x.description := ipf_str(p, 'description', 200);
  x.amount := ipf_money(p -> 'amount');
  x.account_id := ipf_str(p, 'accountId');
  x.to_account_id := nullif(ipf_str(p, 'toAccountId'), '');
  x.category_id := nullif(ipf_str(p, 'categoryId'), '');
  x.method := case when p ->> 'method' in ('especie','cheque','deposito','pix','cartao','debito','boleto') then p ->> 'method' else '' end;
  x.fund := case when p ->> 'fund' = 'casa_nova' then 'casa_nova' else '' end;
  x.notes := ipf_str(p, 'notes', 2000);
  if x.date = '' then perform ipf_fail('Informe a data do lançamento.'); end if;
  if x.kind is null then perform ipf_fail('Tipo de lançamento inválido.'); end if;
  if x.amount is null or x.amount <= 0 then perform ipf_fail('Informe um valor maior que zero.'); end if;
  if x.amount > 99999999 then perform ipf_fail('Valor alto demais.'); end if;
  if x.description = '' then perform ipf_fail('Informe a descrição.'); end if;
  if not exists (select 1 from ipf_fin_accounts where id = x.account_id) then perform ipf_fail('Conta inválida.'); end if;
  if x.kind = 'transferencia' then
    if x.to_account_id is null or not exists (select 1 from ipf_fin_accounts where id = x.to_account_id) then
      perform ipf_fail('Escolha a conta de destino da transferência.');
    end if;
    if x.to_account_id = x.account_id then perform ipf_fail('A conta de destino precisa ser diferente da de origem.'); end if;
    x.category_id := null;
  else
    x.to_account_id := null;
    select * into cat from ipf_fin_categories where id = x.category_id;
    if not found then perform ipf_fail('Escolha a categoria.'); end if;
    if cat.kind <> 'interno' and cat.kind <> x.kind then perform ipf_fail('A categoria não combina com o tipo do lançamento.'); end if;
  end if;
  if exists (select 1 from ipf_fin_accounts where id = x.account_id and kind = 'banco')
     or exists (select 1 from ipf_fin_accounts where id = x.to_account_id and kind = 'banco') then
    perform ipf_fail('Lance na subconta (por exemplo, Conta Corrente), não na conta-mãe do banco.');
  end if;
  return x;
end $$;

create or replace function public.ipf_fin_entry_label(x public.ipf_fin_entries) returns text
language sql stable set search_path = public as $$
  select ipf_date_br(x.date) || ' · ' || x.description || ' · R$ ' || to_char(x.amount, 'FM999999990.00')
$$;

create or replace function public.ipf_upsert_fin_entry(p jsonb, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare v_id text := ipf_valid_id(p ->> 'id', 'x'); x ipf_fin_entries; ex ipf_fin_entries; changes text[] := '{}';
begin
  x := ipf_fin_entry_from(p, v_id);
  select * into ex from ipf_fin_entries where id = v_id for update;
  if found then
    if ex.date is distinct from x.date then changes := changes || ('Data: ' || ipf_date_br(ex.date) || ' → ' || ipf_date_br(x.date)); end if;
    if ex.amount is distinct from x.amount then changes := changes || ('Valor: ' || ex.amount || ' → ' || x.amount); end if;
    if ex.description is distinct from x.description then changes := changes || ('Descrição: ' || ex.description || ' → ' || x.description); end if;
    if ex.kind is distinct from x.kind then changes := changes || ('Tipo: ' || ex.kind || ' → ' || x.kind); end if;
    if ex.account_id is distinct from x.account_id or ex.to_account_id is distinct from x.to_account_id then changes := changes || 'Conta alterada'::text; end if;
    if ex.category_id is distinct from x.category_id then
      changes := changes || ('Categoria: ' || coalesce((select name from ipf_fin_categories where id = ex.category_id), '(vazio)') || ' → '
                             || coalesce((select name from ipf_fin_categories where id = x.category_id), '(vazio)'));
    end if;
    if ex.method is distinct from x.method or ex.fund is distinct from x.fund or ex.notes is distinct from x.notes then
      changes := changes || 'Forma, fundo ou observações alterados'::text;
    end if;
    update ipf_fin_entries set date = x.date, kind = x.kind, description = x.description, amount = x.amount,
      account_id = x.account_id, to_account_id = x.to_account_id, category_id = x.category_id, method = x.method,
      fund = x.fund, notes = x.notes, updated_at = now(), updated_by = me.username
     where id = v_id;
    if cardinality(changes) > 0 then
      perform ipf_log_add(me, 'editou', 'financeiro', v_id, ipf_fin_entry_label(x), '', array_to_string(changes, ' | '));
    end if;
  else
    x.created_at := now(); x.updated_at := now(); x.created_by := me.username; x.updated_by := me.username;
    insert into ipf_fin_entries select x.*;
    perform ipf_log_add(me, 'criou', 'financeiro', v_id, ipf_fin_entry_label(x), '', '');
  end if;
end $$;

create or replace function public.ipf_delete_fin_entry(v_id text, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare ex ipf_fin_entries;
begin
  select * into ex from ipf_fin_entries where id = v_id;
  if not found then return; end if;
  delete from ipf_fin_entries where id = v_id;
  perform ipf_log_add(me, 'excluiu', 'financeiro', v_id, ipf_fin_entry_label(ex), '', '');
end $$;

-- extrato em lote (planilha): cada linha vira um lançamento; nada é apagado
create or replace function public.ipf_import_fin_entries(p jsonb, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare r jsonb; x ipf_fin_entries; n int := 0; tot_in numeric := 0; tot_out numeric := 0;
begin
  if jsonb_typeof(p -> 'entries') <> 'array' then perform ipf_fail('Planilha inválida.'); end if;
  if jsonb_array_length(p -> 'entries') > 5000 then perform ipf_fail('Planilha grande demais (máximo de 5000 linhas).'); end if;
  for r in select * from jsonb_array_elements(p -> 'entries') loop
    if jsonb_typeof(r) <> 'object' then continue; end if;
    begin
      x := ipf_fin_entry_from(r - 'id', 'x-' || left(replace(gen_random_uuid()::text, '-', ''), 12));
    exception when others then
      perform ipf_fail('Linha ' || (n + 1) || ' (' || coalesce(r ->> 'description', '') || '): ' || sqlerrm);
    end;
    x.created_at := clock_timestamp(); x.updated_at := x.created_at; x.created_by := me.username; x.updated_by := me.username;
    insert into ipf_fin_entries select x.*;
    n := n + 1;
    if x.kind = 'receita' then tot_in := tot_in + x.amount; elsif x.kind = 'despesa' then tot_out := tot_out + x.amount; end if;
  end loop;
  perform ipf_log_add(me, 'importou', 'financeiro', '', 'Extrato', '',
    n || ' lançamento(s): entradas R$ ' || tot_in || ', saídas R$ ' || tot_out);
end $$;

create or replace function public.ipf_upsert_fin_account(p jsonb, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare v_id text := ipf_valid_id(p ->> 'id', 'a'); v_name text := ipf_str(p, 'name', 80);
  v_parent text := nullif(ipf_str(p, 'parentId'), ''); v_kind text := coalesce(p ->> 'kind', 'corrente');
  v_open numeric := coalesce(ipf_money(p -> 'openingBalance'), 0); ex ipf_fin_accounts;
begin
  if v_name = '' then perform ipf_fail('Informe o nome da conta.'); end if;
  if v_kind not in ('banco','corrente','caixa','capital','poupanca','aplicacao') then v_kind := 'corrente'; end if;
  if v_parent is not null then
    if v_parent = v_id or not exists (select 1 from ipf_fin_accounts where id = v_parent and parent_id is null) then
      perform ipf_fail('Conta-mãe inválida.');
    end if;
    if exists (select 1 from ipf_fin_accounts where parent_id = v_id) then perform ipf_fail('Esta conta já tem subcontas.'); end if;
  end if;
  if v_kind = 'banco' and v_parent is not null then perform ipf_fail('A conta-mãe do banco não pode ficar dentro de outra.'); end if;
  if v_kind = 'banco' and exists (select 1 from ipf_fin_entries where account_id = v_id or to_account_id = v_id) then
    perform ipf_fail('Esta conta já tem lançamentos; não pode virar conta-mãe.');
  end if;
  select * into ex from ipf_fin_accounts where id = v_id for update;
  if found then
    update ipf_fin_accounts set name = v_name, parent_id = v_parent, kind = v_kind,
      opening_balance = case when v_kind = 'banco' then 0 else v_open end,
      opening_date = ipf_date_or_empty(p ->> 'openingDate'), active = coalesce((p ->> 'active')::boolean, true)
     where id = v_id;
    perform ipf_log_add(me, 'editou', 'conta', v_id, v_name, '',
      case when ex.opening_balance <> v_open then 'Saldo inicial: ' || ex.opening_balance || ' → ' || v_open else '' end);
  else
    insert into ipf_fin_accounts (id, name, parent_id, kind, opening_balance, opening_date, sort)
    values (v_id, v_name, v_parent, v_kind, case when v_kind = 'banco' then 0 else v_open end, ipf_date_or_empty(p ->> 'openingDate'),
            coalesce((select max(sort) from ipf_fin_accounts), 0) + 1);
    perform ipf_log_add(me, 'criou', 'conta', v_id, v_name, '', '');
  end if;
end $$;

create or replace function public.ipf_upsert_fin_category(p jsonb, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare v_id text := ipf_valid_id(p ->> 'id', 'c'); v_name text := ipf_str(p, 'name', 80); v_kind text := p ->> 'kind';
  v_grp text := ipf_str(p, 'grp', 60);
begin
  if v_name = '' then perform ipf_fail('Informe o nome da categoria.'); end if;
  if v_kind not in ('receita','despesa','interno') then perform ipf_fail('Tipo de categoria inválido.'); end if;
  if exists (select 1 from ipf_fin_categories where id = v_id) then
    if exists (select 1 from ipf_fin_categories where id = v_id and kind <> v_kind)
       and exists (select 1 from ipf_fin_entries where category_id = v_id) then
      perform ipf_fail('Esta categoria já tem lançamentos; o tipo não pode mudar.');
    end if;
    update ipf_fin_categories set name = v_name, kind = v_kind, grp = v_grp, presb = coalesce((p ->> 'presb')::boolean, false),
      active = coalesce((p ->> 'active')::boolean, true) where id = v_id;
    perform ipf_log_add(me, 'editou', 'categoria', v_id, v_name, '', '');
  else
    insert into ipf_fin_categories (id, name, kind, grp, presb, sort)
    values (v_id, v_name, v_kind, v_grp, coalesce((p ->> 'presb')::boolean, false), coalesce((select max(sort) from ipf_fin_categories where kind = v_kind), 0) + 1);
    perform ipf_log_add(me, 'criou', 'categoria', v_id, v_name, '', '');
  end if;
end $$;

-- comprovantes (recibos e notas fiscais): imagem ou PDF de até 3 MB, guardados no próprio banco
create or replace function public.ipf_upload_fin_file(p jsonb, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare v_entry text := ipf_str(p, 'entryId'); v_mime text := lower(ipf_str(p, 'mime', 80)); v_data bytea; ex ipf_fin_entries;
begin
  select * into ex from ipf_fin_entries where id = v_entry;
  if not found then perform ipf_fail('Lançamento não encontrado.'); end if;
  if v_mime not in ('image/jpeg','image/png','image/webp','application/pdf') then perform ipf_fail('Envie uma foto (JPG ou PNG) ou um PDF.'); end if;
  begin v_data := decode(coalesce(p ->> 'data', ''), 'base64'); exception when others then perform ipf_fail('Arquivo inválido.'); end;
  if length(v_data) = 0 then perform ipf_fail('Arquivo vazio.'); end if;
  if length(v_data) > 3 * 1024 * 1024 then perform ipf_fail('O comprovante passa de 3 MB. Envie uma foto menor ou um PDF mais leve.'); end if;
  if (select count(*) from ipf_fin_files where entry_id = v_entry) >= 10 then perform ipf_fail('Máximo de 10 comprovantes por lançamento.'); end if;
  insert into ipf_fin_files (id, entry_id, name, mime, size, data, created_by)
  values ('f-' || left(replace(gen_random_uuid()::text, '-', ''), 12), v_entry, coalesce(nullif(ipf_str(p, 'name', 120), ''), 'comprovante'),
          v_mime, length(v_data), v_data, me.username);
  perform ipf_log_add(me, 'anexou', 'financeiro', v_entry, ipf_fin_entry_label(ex), '', 'Comprovante: ' || ipf_str(p, 'name', 120));
end $$;

create or replace function public.ipf_delete_fin_file(v_id text, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare f ipf_fin_files; ex ipf_fin_entries;
begin
  select * into f from ipf_fin_files where id = v_id;
  if not found then return; end if;
  select * into ex from ipf_fin_entries where id = f.entry_id;
  delete from ipf_fin_files where id = v_id;
  perform ipf_log_add(me, 'excluiu', 'financeiro', f.entry_id, ipf_fin_entry_label(ex), '', 'Comprovante: ' || f.name);
end $$;

-- ----------------------------------------------------------------------------
-- PONTO DE ENTRADA DO SITE
-- POST /rest/v1/rpc/ipf_api  { "req": { "action", "token", "payload" } }
-- ----------------------------------------------------------------------------
-- ----------------------------------------------------------------------------
-- EBD
-- ----------------------------------------------------------------------------
create or replace function public.ipf_ebd_require_manager(me public.ipf_users) returns void
language plpgsql set search_path = public as $$
begin
  if not ipf_ebd_manager(me) then perform ipf_fail('Só o Secretário da EBD organiza salas, temas e alunos.', 'FORBIDDEN'); end if;
end $$;

create or replace function public.ipf_ebd_require_room(me public.ipf_users, v_room text) returns ipf_ebd_rooms
language plpgsql set search_path = public as $$
declare r ipf_ebd_rooms;
begin
  select * into r from ipf_ebd_rooms where id = v_room;
  if not found then perform ipf_fail('Sala não encontrada.'); end if;
  if not ipf_ebd_manager(me) and not (me.id = any(r.teacher_ids)) then
    perform ipf_fail('Você só faz a chamada e edita os temas das salas em que dá aula.', 'FORBIDDEN');
  end if;
  return r;
end $$;

create or replace function public.ipf_upsert_ebd_room(p jsonb, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare v_id text := ipf_valid_id(p ->> 'id', 'r'); v_name text := ipf_str(p, 'name', 80); v_teachers text[]; ex ipf_ebd_rooms;
begin
  if v_name = '' then perform ipf_fail('Informe o nome da sala.'); end if;
  select coalesce(array_agg(distinct u.id), '{}') into v_teachers from ipf_users u
   where u.id in (select jsonb_array_elements_text(case when jsonb_typeof(p -> 'teacherIds') = 'array' then p -> 'teacherIds' else '[]'::jsonb end));
  select * into ex from ipf_ebd_rooms where id = v_id for update;
  if found then
    update ipf_ebd_rooms set name = v_name, audience = ipf_str(p, 'audience', 80), place = ipf_str(p, 'place', 80),
      teacher_ids = v_teachers, active = coalesce((p ->> 'active')::boolean, true) where id = v_id;
    perform ipf_log_add(me, 'editou', 'sala da EBD', v_id, v_name, '', '');
  else
    insert into ipf_ebd_rooms (id, name, audience, place, teacher_ids, sort)
    values (v_id, v_name, ipf_str(p, 'audience', 80), ipf_str(p, 'place', 80), v_teachers,
            coalesce((select max(sort) from ipf_ebd_rooms), 0) + 1);
    perform ipf_log_add(me, 'criou', 'sala da EBD', v_id, v_name, '', '');
  end if;
end $$;

create or replace function public.ipf_delete_ebd_room(v_id text, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare ex ipf_ebd_rooms;
begin
  -- regra da igreja: só o Conselho (ou o gestor do sistema) exclui sala da EBD
  if not (me.role = 'admin' or coalesce(me.profiles, '{}') && array['conselho','secretario']) then
    perform ipf_fail('Só quem tem o perfil do Conselho pode excluir salas da EBD.', 'FORBIDDEN');
  end if;
  select * into ex from ipf_ebd_rooms where id = v_id;
  if not found then perform ipf_fail('Sala não encontrada.'); end if;
  if exists (select 1 from ipf_ebd_classes where room_id = v_id) then
    perform ipf_fail('Esta sala já tem chamadas. Desative a sala em vez de excluir, para não perder a frequência.');
  end if;
  update ipf_people set ebd_student = false
   where id in (select person_id from ipf_ebd_students where room_id = v_id);
  delete from ipf_ebd_rooms where id = v_id;
  perform ipf_log_add(me, 'excluiu', 'sala da EBD', v_id, ex.name, '', '');
end $$;

-- define quem está matriculado na sala; quem estava em outra sala muda para esta
create or replace function public.ipf_set_ebd_students(p jsonb, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare v_room text := ipf_str(p, 'roomId'); r ipf_ebd_rooms; v_ids text[]; v_out text[]; n_in int; n_out int;
  v_move text[]; v_clash text; n_move int;
begin
  select * into r from ipf_ebd_rooms where id = v_room;
  if not found then perform ipf_fail('Sala não encontrada.'); end if;
  select coalesce(array_agg(distinct x.id), '{}') into v_ids from ipf_people x
   where x.id in (select jsonb_array_elements_text(case when jsonb_typeof(p -> 'personIds') = 'array' then p -> 'personIds' else '[]'::jsonb end));
  -- cada aluno fica em uma sala só: quem já é de outra sala só muda se a troca foi confirmada (moveIds)
  select coalesce(array_agg(x), '{}') into v_move
    from jsonb_array_elements_text(case when jsonb_typeof(p -> 'moveIds') = 'array' then p -> 'moveIds' else '[]'::jsonb end) x;
  select string_agg(x.name || ' (' || o.name || ')', ', ' order by x.name) into v_clash
    from ipf_ebd_students s join ipf_people x on x.id = s.person_id join ipf_ebd_rooms o on o.id = s.room_id
   where s.person_id = any(v_ids) and s.room_id <> v_room and not (s.person_id = any(v_move));
  if v_clash is not null then
    perform ipf_fail('Cada aluno fica em uma sala só. Já estão em outra sala: ' || v_clash || '. Confirme a mudança de sala para cada um.');
  end if;
  select count(*) into n_move from ipf_ebd_students s where s.person_id = any(v_ids) and s.room_id <> v_room;
  select coalesce(array_agg(person_id), '{}') into v_out from ipf_ebd_students where room_id = v_room and not (person_id = any(v_ids));
  delete from ipf_ebd_students where room_id = v_room and person_id = any(v_out);
  get diagnostics n_out = row_count;
  insert into ipf_ebd_students (person_id, room_id, since)
  select x, v_room, to_char(now() at time zone 'America/Sao_Paulo', 'YYYY-MM-DD') from unnest(v_ids) x
  on conflict (person_id) do update set room_id = excluded.room_id,
    since = case when ipf_ebd_students.room_id = excluded.room_id then ipf_ebd_students.since else excluded.since end;
  update ipf_people set ebd_student = true where id = any(v_ids) and not ebd_student;
  update ipf_people set ebd_student = false where id = any(v_out) and not exists (select 1 from ipf_ebd_students s where s.person_id = ipf_people.id);
  select count(*) into n_in from unnest(v_ids);
  perform ipf_log_add(me, 'editou', 'sala da EBD', v_room, r.name, '', n_in || ' aluno(s) matriculado(s)' ||
    case when n_out > 0 then ', ' || n_out || ' saíram' else '' end || case when n_move > 0 then ', ' || n_move || ' vieram de outra sala' else '' end);
end $$;

create or replace function public.ipf_upsert_ebd_theme(p jsonb, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare v_id text := ipf_valid_id(p ->> 'id', 't'); v_title text := ipf_str(p, 'title', 160); v_room text := ipf_str(p, 'roomId');
  ex ipf_ebd_themes; v_lessons jsonb;
begin
  if v_title = '' then perform ipf_fail('Informe o tema.'); end if;
  select * into ex from ipf_ebd_themes where id = v_id for update;
  if found and ex.room_id <> v_room then perform ipf_ebd_require_room(me, ex.room_id); end if;
  perform ipf_ebd_require_room(me, v_room);
  select coalesce(jsonb_agg(jsonb_build_object('date', ipf_date_or_empty(l ->> 'date'), 'title', left(coalesce(l ->> 'title', ''), 160),
           'teacher', left(coalesce(l ->> 'teacher', ''), 80)) order by ipf_date_or_empty(l ->> 'date')), '[]'::jsonb)
    into v_lessons
    from jsonb_array_elements(case when jsonb_typeof(p -> 'lessons') = 'array' then p -> 'lessons' else '[]'::jsonb end) l
   where coalesce(l ->> 'title', '') <> '' or coalesce(l ->> 'date', '') <> '';
  if jsonb_array_length(v_lessons) > 60 then perform ipf_fail('No máximo 60 lições por tema.'); end if;
  if ex.id is not null then
    update ipf_ebd_themes set room_id = v_room, title = v_title, material = ipf_str(p, 'material', 160),
      start_date = ipf_date_or_empty(p ->> 'startDate'), end_date = ipf_date_or_empty(p ->> 'endDate'), lessons = v_lessons,
      notes = ipf_str(p, 'notes', 2000), updated_at = now(), updated_by = me.username where id = v_id;
    perform ipf_log_add(me, 'editou', 'tema da EBD', v_id, v_title, '', '');
  else
    insert into ipf_ebd_themes (id, room_id, title, material, start_date, end_date, lessons, notes, updated_by)
    values (v_id, v_room, v_title, ipf_str(p, 'material', 160), ipf_date_or_empty(p ->> 'startDate'), ipf_date_or_empty(p ->> 'endDate'),
            v_lessons, ipf_str(p, 'notes', 2000), me.username);
    perform ipf_log_add(me, 'criou', 'tema da EBD', v_id, v_title, '', '');
  end if;
end $$;

create or replace function public.ipf_delete_ebd_theme(v_id text, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare ex ipf_ebd_themes;
begin
  select * into ex from ipf_ebd_themes where id = v_id;
  if not found then perform ipf_fail('Tema não encontrado.'); end if;
  perform ipf_ebd_require_room(me, ex.room_id);
  delete from ipf_ebd_themes where id = v_id;
  perform ipf_log_add(me, 'excluiu', 'tema da EBD', v_id, ex.title, '', '');
end $$;

-- uma chamada por sala e por domingo: salvar de novo a mesma data atualiza a chamada
create or replace function public.ipf_save_ebd_class(p jsonb, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare v_room text := ipf_str(p, 'roomId'); v_date text := ipf_date_or_empty(p ->> 'date'); r ipf_ebd_rooms; ex ipf_ebd_classes;
  v_present text[]; v_vis int; v_com int; v_nao int; v_other int; v_theme text := nullif(ipf_str(p, 'themeId'), ''); v_id text;
  v_just text[]; v_roster text[]; v_reasons jsonb; v_clash text;
begin
  r := ipf_ebd_require_room(me, v_room);
  if v_date = '' then perform ipf_fail('Informe a data da aula.'); end if;
  if v_date > to_char((now() at time zone 'America/Sao_Paulo') + interval '1 day', 'YYYY-MM-DD') then
    perform ipf_fail('A chamada não pode ser de uma data futura.');
  end if;
  if v_theme is not null and not exists (select 1 from ipf_ebd_themes where id = v_theme and room_id = v_room) then v_theme := null; end if;
  select coalesce(array_agg(distinct x.id), '{}') into v_present from ipf_people x
   where x.id in (select jsonb_array_elements_text(case when jsonb_typeof(p -> 'present') = 'array' then p -> 'present' else '[]'::jsonb end));
  -- aluno de outra sala não pode ser marcado aqui (cada aluno fica em uma sala só); chamadas antigas continuam valendo
  select string_agg(x.name || ' (' || o.name || ')', ', ' order by x.name) into v_clash
    from ipf_ebd_students s join ipf_people x on x.id = s.person_id join ipf_ebd_rooms o on o.id = s.room_id
   where s.person_id = any(v_present) and s.room_id <> v_room
     and not exists (select 1 from ipf_ebd_classes c where c.room_id = v_room and c.date = v_date and s.person_id = any(c.present));
  if v_clash is not null then
    perform ipf_fail('Cada aluno fica em uma sala só. A chamada deles é feita na sala deles: ' || v_clash || '.');
  end if;
  -- falta justificada: só de quem não está presente; o motivo é opcional
  select coalesce(array_agg(distinct x.id), '{}') into v_just from ipf_people x
   where x.id in (select jsonb_array_elements_text(case when jsonb_typeof(p -> 'justified') = 'array' then p -> 'justified' else '[]'::jsonb end))
     and not (x.id = any(v_present));
  select coalesce(jsonb_object_agg(k, left(btrim(v), 160)), '{}'::jsonb) into v_reasons
    from jsonb_each_text(case when jsonb_typeof(p -> 'reasons') = 'object' then p -> 'reasons' else '{}'::jsonb end) as e(k, v)
   where k = any(v_just) and btrim(v) <> '';
  select coalesce(array_agg(person_id), '{}') into v_roster from ipf_ebd_students where room_id = v_room;
  v_vis := greatest(0, least(500, coalesce((p ->> 'visitors')::int, 0)));
  select count(*) filter (where status = 'comungante'), count(*) filter (where status = 'nao_comungante'),
         count(*) filter (where status not in ('comungante','nao_comungante'))
    into v_com, v_nao, v_other from ipf_people where id = any(v_present);
  select * into ex from ipf_ebd_classes where room_id = v_room and date = v_date for update;
  if found then
    update ipf_ebd_classes set theme_id = v_theme, lesson = ipf_str(p, 'lesson', 160), teacher = ipf_str(p, 'teacher', 80),
      present = v_present, visitors = v_vis, visitor_names = ipf_str(p, 'visitorNames', 1000),
      bibles = greatest(0, least(500, coalesce((p ->> 'bibles')::int, 0))), offering = greatest(0, coalesce(ipf_money(p -> 'offering'), 0)),
      notes = ipf_str(p, 'notes', 2000), n_com = v_com, n_naocom = v_nao, n_visit = v_vis + v_other,
      justified = v_just, reasons = v_reasons, roster = v_roster,
      updated_at = now(), updated_by = me.username
     where id = ex.id;
    perform ipf_log_add(me, 'editou', 'chamada da EBD', ex.id, r.name || ' · ' || ipf_date_br(v_date), '',
      'Presentes: ' || (cardinality(ex.present) + ex.visitors) || ' → ' || (cardinality(v_present) + v_vis));
  else
    v_id := ipf_valid_id(p ->> 'id', 'k');
    insert into ipf_ebd_classes (id, room_id, date, theme_id, lesson, teacher, present, visitors, visitor_names, bibles, offering, notes,
                                 n_com, n_naocom, n_visit, justified, reasons, roster, created_by, updated_by)
    values (v_id, v_room, v_date, v_theme, ipf_str(p, 'lesson', 160), ipf_str(p, 'teacher', 80), v_present, v_vis,
            ipf_str(p, 'visitorNames', 1000), greatest(0, least(500, coalesce((p ->> 'bibles')::int, 0))),
            greatest(0, coalesce(ipf_money(p -> 'offering'), 0)), ipf_str(p, 'notes', 2000), v_com, v_nao, v_vis + v_other,
            v_just, v_reasons, v_roster, me.username, me.username);
    perform ipf_log_add(me, 'criou', 'chamada da EBD', v_id, r.name || ' · ' || ipf_date_br(v_date), '',
      'Presentes: ' || (cardinality(v_present) + v_vis));
  end if;
end $$;

create or replace function public.ipf_delete_ebd_class(v_id text, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare ex ipf_ebd_classes; r ipf_ebd_rooms;
begin
  select * into ex from ipf_ebd_classes where id = v_id;
  if not found then perform ipf_fail('Chamada não encontrada.'); end if;
  r := ipf_ebd_require_room(me, ex.room_id);
  delete from ipf_ebd_classes where id = v_id;
  perform ipf_log_add(me, 'excluiu', 'chamada da EBD', v_id, r.name || ' · ' || ipf_date_br(ex.date), '', '');
end $$;

-- domingo de classe única (só quem organiza a EBD)
create or replace function public.ipf_upsert_ebd_special(p jsonb, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare v_id text := ipf_valid_id(p ->> 'id', 'u'); v_date text := ipf_date_or_empty(p ->> 'date'); v_title text := ipf_str(p, 'title', 160);
  ex ipf_ebd_specials;
begin
  if v_date = '' then perform ipf_fail('Informe a data do domingo.'); end if;
  if v_title = '' then perform ipf_fail('Informe o tema da classe única.'); end if;
  if exists (select 1 from ipf_ebd_specials where date = v_date and id <> v_id) then
    perform ipf_fail('Já existe uma classe única em ' || ipf_date_br(v_date) || '.');
  end if;
  select * into ex from ipf_ebd_specials where id = v_id for update;
  if found then
    update ipf_ebd_specials set date = v_date, title = v_title, speaker = ipf_str(p, 'speaker', 120), place = ipf_str(p, 'place', 80),
      notes = ipf_str(p, 'notes', 2000), updated_at = now(), updated_by = me.username where id = v_id;
    perform ipf_log_add(me, 'editou', 'classe única da EBD', v_id, ipf_date_br(v_date) || ' · ' || v_title, '', '');
  else
    insert into ipf_ebd_specials (id, date, title, speaker, place, notes, updated_by)
    values (v_id, v_date, v_title, ipf_str(p, 'speaker', 120), ipf_str(p, 'place', 80), ipf_str(p, 'notes', 2000), me.username);
    perform ipf_log_add(me, 'criou', 'classe única da EBD', v_id, ipf_date_br(v_date) || ' · ' || v_title, '', '');
  end if;
end $$;

create or replace function public.ipf_delete_ebd_special(v_id text, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare ex ipf_ebd_specials;
begin
  select * into ex from ipf_ebd_specials where id = v_id;
  if not found then perform ipf_fail('Classe única não encontrada.'); end if;
  delete from ipf_ebd_specials where id = v_id;
  perform ipf_log_add(me, 'excluiu', 'classe única da EBD', v_id, ipf_date_br(ex.date) || ' · ' || ex.title, '', '');
end $$;

-- prêmio de frequência (só quem organiza a EBD); os premiados são calculados na tela a partir das chamadas
create or replace function public.ipf_upsert_ebd_award(p jsonb, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare v_id text := ipf_valid_id(p ->> 'id', 'w'); v_title text := ipf_str(p, 'title', 160);
  v_start text := ipf_date_or_empty(p ->> 'startDate'); v_end text := ipf_date_or_empty(p ->> 'endDate');
  v_room text := nullif(ipf_str(p, 'roomId'), ''); ex ipf_ebd_awards;
begin
  if v_title = '' then perform ipf_fail('Informe o nome do prêmio.'); end if;
  if v_start = '' or v_end = '' or v_end < v_start then perform ipf_fail('Confira o período do prêmio.'); end if;
  if v_room is not null and not exists (select 1 from ipf_ebd_rooms where id = v_room) then v_room := null; end if;
  select * into ex from ipf_ebd_awards where id = v_id for update;
  if found then
    update ipf_ebd_awards set title = v_title, prize = ipf_str(p, 'prize', 160), start_date = v_start, end_date = v_end,
      min_pct = greatest(0, least(100, coalesce((p ->> 'minPct')::int, 90))), top_n = greatest(0, least(500, coalesce((p ->> 'topN')::int, 0))),
      room_id = v_room, notes = ipf_str(p, 'notes', 2000), updated_at = now(), updated_by = me.username where id = v_id;
    perform ipf_log_add(me, 'editou', 'prêmio da EBD', v_id, v_title, '', '');
  else
    insert into ipf_ebd_awards (id, title, prize, start_date, end_date, min_pct, top_n, room_id, notes, updated_by)
    values (v_id, v_title, ipf_str(p, 'prize', 160), v_start, v_end, greatest(0, least(100, coalesce((p ->> 'minPct')::int, 90))),
            greatest(0, least(500, coalesce((p ->> 'topN')::int, 0))), v_room, ipf_str(p, 'notes', 2000), me.username);
    perform ipf_log_add(me, 'criou', 'prêmio da EBD', v_id, v_title, '', '');
  end if;
end $$;

create or replace function public.ipf_delete_ebd_award(v_id text, me public.ipf_users) returns void
language plpgsql set search_path = public as $$
declare ex ipf_ebd_awards;
begin
  select * into ex from ipf_ebd_awards where id = v_id;
  if not found then perform ipf_fail('Prêmio não encontrado.'); end if;
  delete from ipf_ebd_awards where id = v_id;
  perform ipf_log_add(me, 'excluiu', 'prêmio da EBD', v_id, ex.title, '', '');
end $$;

create or replace function public.ipf_api(req jsonb) returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare
  v_action text := coalesce(req ->> 'action', '');
  p jsonb := coalesce(req -> 'payload', '{}'::jsonb);
  me ipf_users;
  v_msg text; v_code text;
begin
  if jsonb_typeof(p) <> 'object' then p := '{}'::jsonb; end if;
  if v_action = 'ping' then return jsonb_build_object('ok', true); end if;
  if v_action = 'login' then return ipf_login(p); end if;

  begin
    me := ipf_auth(req ->> 'token');

    if v_action = 'logout' then
      delete from ipf_sessions where token = (req ->> 'token')::uuid;
      perform ipf_log_add(me, 'logout', 'sessão', '', '', '', '');
      return jsonb_build_object('ok', true);
    end if;
    if v_action = 'getAll' then
      return jsonb_build_object('ok', true, 'data', ipf_get_all(me), 'me', ipf_user_json(me, true));
    end if;
    if v_action = 'acceptPrivacy' then
      if me.privacy_accepted_at is null then
        update ipf_users set privacy_accepted_at = now() where id = me.id returning * into me;
        perform ipf_log_add(me, 'privacidade', 'usuário', me.id, me.name || ' (' || me.username || ')', '',
                            'Aceitou o aviso de privacidade (LGPD)');
      end if;
      return jsonb_build_object('ok', true, 'data', ipf_get_all(me), 'me', ipf_user_json(me, true));
    end if;
    if v_action = 'getFinFile' then
      perform ipf_require(me, 'financeiro', 1);
      return coalesce((select jsonb_build_object('ok', true, 'file', jsonb_build_object('id', f.id, 'name', f.name, 'mime', f.mime,
                         'data', translate(encode(f.data, 'base64'), E'\n', '')))
                         from ipf_fin_files f where f.id = ipf_str(p, 'id')),
                      jsonb_build_object('ok', false, 'error', 'Comprovante não encontrado.', 'code', 'ERROR'));
    end if;
    if v_action = 'getLog' then
      perform ipf_require_admin(me);
      return jsonb_build_object('ok', true, 'log', ipf_get_log(1000), 'notify', ipf_notify_status());
    end if;

    perform pg_advisory_xact_lock(hashtext('ipf_api'));
    case v_action
      when 'upsertEvent' then perform ipf_require(me, 'programacoes', 2); perform ipf_upsert_event(p, me);
      when 'deleteEvent' then perform ipf_require(me, 'programacoes', 2); perform ipf_delete_event(ipf_str(p, 'id'), me);
      when 'upsertMinistry' then perform ipf_require(me, 'programacoes', 2); perform ipf_upsert_ministry(p, me);
      when 'deleteMinistry' then perform ipf_require(me, 'programacoes', 2); perform ipf_delete_ministry(ipf_str(p, 'id'), me);
      when 'upsertUser' then perform ipf_require_admin(me); perform ipf_upsert_user(p, me);
      when 'deleteUser' then perform ipf_require_admin(me); perform ipf_delete_user(ipf_str(p, 'id'), me);
      when 'setPassword' then
        if me.role <> 'admin' and me.id <> coalesce(p ->> 'id', '') then perform ipf_fail('Sem permissão.', 'FORBIDDEN'); end if;
        perform ipf_set_password(ipf_str(p, 'id'), p ->> 'password', me);
      when 'importAll' then perform ipf_require_admin(me); perform ipf_import_all(p, me);
      when 'upsertPerson' then perform ipf_require(me, 'membros', 2); perform ipf_upsert_person(p, me);
      when 'deletePerson' then perform ipf_require(me, 'membros', 2); perform ipf_delete_person(ipf_str(p, 'id'), me);
      when 'importPeople' then perform ipf_require(me, 'membros', 2); perform ipf_import_people(p, me);
      when 'movePerson' then perform ipf_require(me, 'membros', 2); perform ipf_move_person(p, me);
      when 'deletePersonMove' then perform ipf_require(me, 'membros', 2); perform ipf_delete_person_move(ipf_str(p, 'id'), me);
      when 'upsertFinEntry' then perform ipf_require(me, 'financeiro', 2); perform ipf_upsert_fin_entry(p, me);
      when 'deleteFinEntry' then perform ipf_require(me, 'financeiro', 2); perform ipf_delete_fin_entry(ipf_str(p, 'id'), me);
      when 'importFinEntries' then perform ipf_require(me, 'financeiro', 2); perform ipf_import_fin_entries(p, me);
      when 'upsertFinAccount' then perform ipf_require(me, 'financeiro', 2); perform ipf_upsert_fin_account(p, me);
      when 'upsertFinCategory' then perform ipf_require(me, 'financeiro', 2); perform ipf_upsert_fin_category(p, me);
      when 'uploadFinFile' then perform ipf_require(me, 'financeiro', 2); perform ipf_upload_fin_file(p, me);
      when 'deleteFinFile' then perform ipf_require(me, 'financeiro', 2); perform ipf_delete_fin_file(ipf_str(p, 'id'), me);
      when 'upsertEbdRoom' then perform ipf_require(me, 'ebd', 2); perform ipf_ebd_require_manager(me); perform ipf_upsert_ebd_room(p, me);
      when 'deleteEbdRoom' then perform ipf_require(me, 'ebd', 1); perform ipf_delete_ebd_room(ipf_str(p, 'id'), me);
      when 'setEbdStudents' then perform ipf_require(me, 'ebd', 2); perform ipf_ebd_require_manager(me); perform ipf_set_ebd_students(p, me);
      when 'upsertEbdTheme' then perform ipf_require(me, 'ebd', 2); perform ipf_upsert_ebd_theme(p, me);
      when 'deleteEbdTheme' then perform ipf_require(me, 'ebd', 2); perform ipf_delete_ebd_theme(ipf_str(p, 'id'), me);
      when 'saveEbdClass' then perform ipf_require(me, 'ebd', 2); perform ipf_save_ebd_class(p, me);
      when 'deleteEbdClass' then perform ipf_require(me, 'ebd', 2); perform ipf_delete_ebd_class(ipf_str(p, 'id'), me);
      when 'upsertEbdSpecial' then perform ipf_require(me, 'ebd', 2); perform ipf_ebd_require_manager(me); perform ipf_upsert_ebd_special(p, me);
      when 'deleteEbdSpecial' then perform ipf_require(me, 'ebd', 2); perform ipf_ebd_require_manager(me); perform ipf_delete_ebd_special(ipf_str(p, 'id'), me);
      when 'upsertEbdAward' then perform ipf_require(me, 'ebd', 2); perform ipf_ebd_require_manager(me); perform ipf_upsert_ebd_award(p, me);
      when 'deleteEbdAward' then perform ipf_require(me, 'ebd', 2); perform ipf_ebd_require_manager(me); perform ipf_delete_ebd_award(ipf_str(p, 'id'), me);
      else perform ipf_fail('Ação desconhecida: ' || v_action);
    end case;

    select * into me from ipf_users where id = me.id;
    return jsonb_build_object('ok', true, 'data', ipf_get_all(me), 'me', ipf_user_json(me, true));
  exception when others then
    get stacked diagnostics v_msg = message_text, v_code = pg_exception_hint;
    if coalesce(v_code, '') not in ('AUTH', 'FORBIDDEN', 'ERROR') then
      raise log 'ipf_api % falhou: %', v_action, v_msg;
      if v_code is null or v_code = '' then v_code := 'ERROR'; end if;
    end if;
    return jsonb_build_object('ok', false, 'error', v_msg, 'code', v_code);
  end;
end $$;

-- ----------------------------------------------------------------------------
-- CARTEIRO (Apps Script): lembretes 48h antes e alertas por e-mail
-- ----------------------------------------------------------------------------
create or replace function public.ipf_carteiro(secret text, whatsapp text default '') returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if secret is null or secret <> (select value from ipf_settings where key = 'carteiro_secret') then
    return jsonb_build_object('ok', false, 'error', 'Senha do carteiro inválida.');
  end if;
  insert into ipf_settings (key, value) values ('carteiro_last_run', now()::text), ('whatsapp_provider', coalesce(whatsapp, ''))
  on conflict (key) do update set value = excluded.value;

  return jsonb_build_object('ok', true,
    'reminders', coalesce((
      select jsonb_agg(ipf_event_json(e) || jsonb_build_object('ministryName', ipf_ministry_name(e.ministry_id),
                                                               'dateBr', ipf_date_br(e.date)))
        from ipf_events e
       where e.reminder_sent_at is null and e.status <> 'Concluída'
         and e.date ~ '^\d{4}-\d{2}-\d{2}$' and e.time ~ '^\d{2}:\d{2}$'
         and (e.date || ' ' || e.time)::timestamp at time zone 'America/Sao_Paulo' > now()
         and (e.date || ' ' || e.time)::timestamp at time zone 'America/Sao_Paulo' <= now() + interval '48 hours'
    ), '[]'::jsonb),
    'alerts', coalesce((
      select jsonb_agg(jsonb_build_object('id', o.id, 'to', array_to_string(o.to_emails, ','), 'subject', o.subject, 'body', o.body) order by o.id)
        from ipf_outbox o where o.sent_at is null and o.created_at > now() - interval '3 days'
    ), '[]'::jsonb));
end $$;

-- result: { reminders: [{ id, details }], alerts: [{ id, error }] }
create or replace function public.ipf_carteiro_feito(secret text, result jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r jsonb; e ipf_events; sys ipf_users;
begin
  if secret is null or secret <> (select value from ipf_settings where key = 'carteiro_secret') then
    return jsonb_build_object('ok', false, 'error', 'Senha do carteiro inválida.');
  end if;
  sys.id := ''; sys.username := 'sistema'; sys.name := 'Sistema';
  for r in select * from jsonb_array_elements(coalesce(result -> 'reminders', '[]'::jsonb)) loop
    update ipf_events set reminder_sent_at = now() where id = r ->> 'id' and reminder_sent_at is null returning * into e;
    if found then
      perform ipf_log_add(sys, 'lembrete', 'programação', e.id, e.title, e.responsible, coalesce(r ->> 'details', ''));
    end if;
  end loop;
  for r in select * from jsonb_array_elements(coalesce(result -> 'alerts', '[]'::jsonb)) loop
    update ipf_outbox set sent_at = now(), error = nullif(r ->> 'error', '') where id = (r ->> 'id')::bigint;
  end loop;
  return jsonb_build_object('ok', true);
end $$;

-- ----------------------------------------------------------------------------
-- PERMISSÕES: o público só chama as três funções de entrada
-- ----------------------------------------------------------------------------
do $$
declare f record;
begin
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname like 'ipf\_%' loop
    execute format('revoke all on function %s from public, anon, authenticated', f.sig);
  end loop;
end $$;
grant execute on function public.ipf_api(jsonb) to anon, authenticated;
grant execute on function public.ipf_carteiro(text, text) to anon, authenticated;
grant execute on function public.ipf_carteiro_feito(text, jsonb) to anon, authenticated;
-- área do Conselho (supabase/conselho.sql), se já tiver sido instalada
do $$
begin
  if to_regprocedure('public.ipf_conselho(jsonb)') is not null then
    grant execute on function public.ipf_conselho(jsonb) to anon, authenticated;
  end if;
end $$;
