# Gestão de Programações · Igreja Presbiteriana Filadélfia

Aplicação web de arquivo único (`index.html`) para organizar as programações, os ministérios e os usuários da igreja. Funciona direto no navegador, sem servidor e sem instalação.

## Como usar

1. Abra o `index.html` no navegador (ou publique pelo GitHub Pages).
2. Entre com o acesso de demonstração: usuário `admin`, senha `admin123`.
3. Troque a senha do administrador em **Usuários → Redefinir senha**.

## Funcionalidades

- **Dashboard**: indicadores por status, barra de distribuição, calendário mensal e próximas programações, com filtros por período, ministério e responsável.
- **Programações**: lista com busca (ignora acentos), filtros por status e por "somente futuras", ordenação por data, título ou status, fluxo de status (Pendente → Em andamento → Concluída), duplicação e exclusão.
- **Ministérios**: cadastro com cor, responsável e barra de progresso das programações concluídas.
- **Usuários** (apenas administradores): perfis, e-mail e WhatsApp, ativação e desativação, e redefinição de senha.
- **Funções e níveis de acesso**: cada login pode ter uma ou mais funções, e o menu mostra só os módulos que ela permite (as regras ficam no banco, em `ipf_access`):

  | Módulo | Edita | Consulta |
  | --- | --- | --- |
  | Programações (dashboard, programações, ministérios) | Líderes de ministério ou sociedade, Conselho | |
  | Membros | Secretário do Conselho | Conselho |
  | Financeiro | Tesoureiro | Conselho |
  | EBD | Secretário da EBD (salas, temas e alunos); Professores (chamada e temas da sua sala) | Conselho |
  | Atas e documentos | Secretário do Conselho | Conselho |
  | Patrimônio | | Conselho |
  | Painel do Gestor, Usuários, Registro de ações | | |

  O gestor (administrador) edita tudo. O Secretário do Conselho também conta como Conselho. Atas e Patrimônio aparecem como "em breve" até serem construídos. Na primeira aplicação do banco, quem já usava o sistema sem ser administrador vira "Líder de ministério ou sociedade", para não perder o acesso às programações.
- **Membros** (rol): lista com busca por nome, telefone, e-mail ou família, filtros por situação, sociedade, bairro e cadastros incompletos, e contadores de comungantes e não comungantes. A ficha guarda dados pessoais, contato, endereço, família, batismo, profissão de fé, admissão, sociedades internas, ofícios, aluno da EBD e a autorização LGPD de cada pessoa. Mostra os aniversariantes do mês e uma lista de atenção pastoral (não comungantes com 14 anos ou mais sem profissão de fé, cadastros sem sexo ou nascimento, sem autorização LGPD ou sem contato). O Conselho só consulta a ficha.
  - A situação (comungante, não comungante, visitante etc.) pode ser trocada direto na lista, sem abrir a ficha.
  - **Importar planilha** (CSV separado por `;`, com as colunas da exportação; só a coluna Nome é obrigatória): cadastra quem ainda não está no rol (o mesmo nome, ignorando acentos) e, para quem já está, só preenche os campos vazios. Dá para importar o rol, completar sexo e nascimento na planilha e importar de novo.
  - **Exportar planilha**: baixa o rol no mesmo formato. Os dados pessoais nunca ficam no repositório.
- **EBD** (Escola Bíblica Dominical):
  - **Salas e temas**: o Secretário da EBD cadastra as salas (público, local e os logins de professor que fazem a chamada), matricula os alunos do rol (cada pessoa fica em uma sala) e cadastra os temas com o material e as lições. O botão "Preencher os domingos" cria uma lição para cada domingo do período. O professor também edita os temas da sua sala.
  - **Chamada pelo celular**: o professor escolhe a sala e o domingo, marca os presentes, conta os visitantes sem cadastro e registra Bíblias e oferta. A chamada separa comungantes, não comungantes e visitantes pela situação de cada pessoa no rol. Salvar de novo a mesma data atualiza a chamada.
  - **Domingo**: painel com cada sala, a lição, os presentes por grupo, os alunos presentes e as salas que ainda não fizeram a chamada.
  - **Frequência**: médias por sala, por mês (para a estatística do Presbitério) e por aluno, com destaque para quem está abaixo de 50%.
- **Financeiro** (tesouraria): o tesoureiro lança entradas, saídas e transferências entre contas; o Conselho só consulta.
  - **Contas**: a conta-mãe SICOOB com as subcontas (Conta Corrente, Conta Corrente do Projeto Casa Nova, Conta Capital, Poupança Cooperada, Aplicação RDC, Aplicação Resgate Automático) e o Caixa físico. Cada subconta tem saldo inicial e data; a conta-mãe soma as subcontas e não recebe lançamentos.
  - **Categorias**: as da planilha do caixa, em grupos (Dízimos e ofertas, Pessoas, Administrativas, Manutenção e patrimônio, Eventos e evangelismo). As marcadas "entra nos 7%" formam a base da contribuição ao Presbitério. Aplicações, resgates e transferências não contam como receita nem como despesa.
  - **Comprovantes**: cada lançamento aceita fotos (reduzidas automaticamente) e PDFs de até 3 MB, até 10 por lançamento. O filtro "Sem comprovante" mostra o que falta anexar.
  - **Telas**: lançamentos do mês ou do ano com busca e filtros, saldos por conta no início e no fim do mês, resumo do ano mês a mês por categoria com o resultado e os 7% do Presbitério.
  - **Importar extrato** (CSV separado por `;` com as colunas Data, Descrição, Entrada, Saída ou Valor, e opcionalmente Categoria, Conta, Forma, Fundo e Observações): lançamentos sem categoria reconhecida entram como "A classificar". Os dados financeiros nunca ficam no repositório.
- **Painel do Gestor** (administradores): logins ativos, aceites da LGPD, alertas, quem acessa cada módulo, pendências (login sem função, sem e-mail, sem aceite) e atalhos para usuários, registro e backup.
- **Aviso de privacidade (LGPD)**: no primeiro acesso, cada login lê e aceita o aviso; o aceite fica registrado com data. O aviso pode ser relido pelo menu.
- **Trocar minha senha**: qualquer login troca a própria senha pelo menu. Senhas novas têm ao menos 6 caracteres.
- **Permissões**: cada participante só altera, muda o status ou exclui as programações que ele mesmo cadastrou. As dos outros abrem só para consulta (é possível duplicá-las). Administradores alteram todas e podem trocar o dono de uma programação. Ministérios podem ser cadastrados por todos, mas só administradores os editam ou excluem.
- **Registro de ações** (apenas administradores): tudo o que cada login fez (entradas, senhas erradas, cadastros, edições com o "antes → depois", mudanças de status, exclusões e lembretes enviados), com filtros por login, tipo de ação e "somente alertas".
- **Alertas**: quando alguém altera ou exclui a programação de outro login, a linha fica em vermelho no registro, o menu mostra um contador e os demais administradores com e-mail cadastrado recebem um e-mail.
- **Lembretes 48h antes**: o responsável de cada programação recebe um e-mail e, se configurado, uma mensagem de WhatsApp.
- **Backup**: exportação e importação dos dados em JSON.
- Tema claro, escuro ou automático, layout responsivo para celular e atalhos de teclado (`N` cria uma nova programação, `/` abre a busca e `Esc` fecha janelas).

## Banco de dados (Supabase)

Os dados ficam no Supabase (Postgres), compartilhados por todos os usuários. O arquivo [`supabase/schema.sql`](supabase/schema.sql) cria tudo o que o sistema usa:

- Tabelas com prefixo `ipf_` (`ipf_users`, `ipf_ministries`, `ipf_events`, `ipf_log`, além de sessões, tentativas de login, fila de e-mails e configurações). Elas não interferem em outras tabelas do mesmo projeto.
- Todas as tabelas têm RLS ligado e nenhuma política: ninguém lê nem grava nelas direto pela chave pública. O site só chama a função `ipf_api`, que aplica as mesmas regras de antes (login, sessão de 7 dias, bloqueio após 5 erros, dono de cada programação, só administradores gerenciam usuários).
- As senhas ficam guardadas com bcrypt (sal aleatório por senha). As senhas antigas, em SHA-256 com sal fixo (`ipf::`), continuam valendo e são convertidas para bcrypt automaticamente no primeiro login certo de cada pessoa.
- O `config.js` tem a URL do projeto e a chave **pública** (`sb_publishable_...`). Nunca coloque a chave secreta no site.

Os dados da planilha antiga (usuários com as mesmas senhas, ministérios, programações e registro) foram copiados para o Supabase em 30/11/2026. As programações antigas sem dono registrado ficaram com o login que as cadastrou (coluna `updatedBy` da planilha).

Para recriar o banco num projeto novo: abra **SQL Editor** no Supabase, cole o `schema.sql` e rode. Depois, entre com um administrador (importando um backup JSON, por exemplo) e ajuste o `config.js`.

O site busca as alterações de outros usuários a cada 60 segundos. Clique em "Banco conectado" para atualizar na hora.

### Área do Conselho (atas)

Instalar uma vez, depois do `schema.sql`: rodar `supabase/conselho.sql` no SQL Editor (pode rodar de novo sem perder dados).
Cria as tabelas `ipf_atas`, `ipf_ata_files` e `ipf_council_refs` e a função `ipf_conselho`, que o site chama em `conselho.js`.

- Acesso: módulo `documentos` de `ipf_access` (gestor e Secretário do Conselho editam; Conselho consulta; os demais não veem).
- Conferência automática: feita no navegador, sem custo, pelos itens do Regulamento para Confecção de Atas (Manual Presbiteriano 2025).
- Revisão completa: botão "Revisar no Claude" copia o pedido para o claude.ai; a resposta (JSON) é colada de volta e fica guardada na ata.
- Textos de Word (.docx) e PDF são lidos no navegador (PDF com `vendor/pdfjs`, licença Apache 2.0).
- Opcional e pago: `supabase/functions/conselho-atas` faz a revisão pela API da Anthropic (lotes). Só aparece no site com
  `insert into ipf_settings (key, value) values ('conselho_ia_auto', '1')` e o segredo `ANTHROPIC_API_KEY` na Edge Function.

### E-mails e WhatsApp (Apps Script como "carteiro")

O Supabase não envia e-mails sozinho, então o Apps Script continua com essa tarefa, usando a conta Google dona do script (limite de cerca de 100 e-mails por dia em contas gratuitas). A cada 5 minutos ele pergunta ao Supabase o que precisa sair e envia:

- **Lembretes 48h antes** ao responsável de cada programação (e-mail e, se configurado, WhatsApp). O lembrete sai uma vez por programação (concluídas não recebem); se a data ou o horário mudar, sai um novo.
- **Alertas** aos administradores com e-mail quando alguém altera ou exclui a programação de outro login.

Instalação:

1. No editor do Apps Script, apague o conteúdo e cole o arquivo [`apps-script/Code.gs`](apps-script/Code.gs).
2. Em **Configurações do projeto → Propriedades do script**, crie `CARTEIRO_SENHA` com o valor da linha `carteiro_secret` da tabela `ipf_settings` no Supabase.
3. Escolha a função **`instalarLembretes`** no menu do topo e clique em **Executar** (uma vez só). Aceite as autorizações que o Google pedir.
4. Confira em **Registro de ações** se os lembretes aparecem como ativos.

WhatsApp: precisa de um serviço pago; configure nas mesmas **Propriedades do script**:

| Propriedade | Valor |
| --- | --- |
| `WHATSAPP_PROVIDER` | `meta` (WhatsApp oficial da Meta) ou `twilio` |
| `META_PHONE_NUMBER_ID`, `META_TOKEN`, `META_TEMPLATE` | dados do WhatsApp Business. O modelo aprovado deve ter 5 variáveis: responsável, título, data, horário e local. Ex.: `Olá, {{1}}! Lembrete da IP Filadélfia: {{2}} acontece em {{3}} às {{4}}, em {{5}}.` |
| `TWILIO_SID`, `TWILIO_TOKEN`, `TWILIO_FROM` | dados da conta Twilio (`TWILIO_CONTENT_SID` opcional, com as mesmas 5 variáveis) |

Sem `WHATSAPP_PROVIDER`, só o e-mail é enviado.

Com `supabaseUrl` vazio no `config.js`, o site funciona em **modo local**: os dados ficam só no navegador (`localStorage`). Nesse modo, use **Exportar backup** com frequência. O mesmo backup pode ser importado depois para o banco de dados.
