# Funcionalidades e mapa de dados do FinaMind

Inventário feito a partir do código, testes e build em 19/12/2026. “Implementado no código/testado” não quer dizer que cada função já foi validada visualmente em navegador ou aparelho. O painel apareceu uma vez no Edge, mas a recarga ficou presa no carregamento; ainda não há captura validada do modo demo.

## O que está implementado

| Área/tela | Comportamento encontrado no código | Cobertura encontrada |
|---|---|---|
| Início | Saldo, entradas/saídas do mês, gastos por categoria, série mensal e movimentações recentes | Widget smoke para saldo, gastos e recentes; séries do banco em teste |
| Transações | Receita, despesa, transferência entre contas, edição, busca e filtros | Testes de valores, saldo, filtros, ordenação, exclusão e busca |
| Contas | Contas corrente, poupança, dinheiro, crédito, investimento, carteira e digital; saldo inicial, arquivamento e padrão | CRUD/widget e cálculos de saldo testados |
| Categorias | Despesa/receita, seed inicial e subcategorias; ativar/desativar e lixeira | Banco e telas cobertos em testes existentes |
| Orçamentos | Limite por categoria/mês e consumo | Banco e tela smoke |
| Metas | Metas de economia, aportes/resgates e metas mensais | Banco e tela smoke |
| Recorrentes | Regras diária/semanal/mensal/anual, pausa, geração vencida e projeção de saldo | Vários limites e estados testados no banco; tela smoke |
| Cartões de crédito | Limite, fechamento/vencimento, compras e parcelas em aberto, cartão ativo/inativo | Dois cartões, compras, parcelas, cancelamento e uso testados |
| Relatórios | Séries por período e exportação/geração PDF | Modelo e bytes de PDF testados; tela smoke |
| Ajustes | Tema, PIN, exportações, Supabase opcional e apagar dados | Parte das telas/ações testada; PIN ao retornar ao app consta como limitação no README |
| Modo demo | `DemoData.load/clear`; dados fictícios, contas, lançamentos, orçamento, metas, recorrentes, cartões e compras | Idempotência, saldo, séries, limpeza e percurso parcial de telas testados |
| Login/sync | Supabase opcional por `--dart-define`; uso local sem credenciais | Auth controller/rotas com fake service; sync não validado contra backend nesta sessão |

## Rotas

- `/` abre o shell com dez áreas: Início, Transações, Orçamentos, Metas, Relatórios, Recorrentes, Contas, Cartões, Categorias e Ajustes.
- `/nova-transacao` abre o formulário com atalho de receita/despesa.
- `/nova-transacao/:id` edita lançamento existente.
- `/entrar` e `/conta` são protegidas por estado de autenticação.

## Dados persistidos e relacionamentos

O SQLite é local e abre com o nome `finamind`; na Web, Drift usa `sqlite3.wasm` e `drift_worker.js` e persiste no armazenamento do navegador. O schema Drift está na versão **3**. Os nomes de coluna abaixo são os nomes físicos derivados do código Dart, salvo quando marcados como SQL manual.

### Tabelas declaradas no Drift

| Tabela | Campos persistidos |
|---|---|
| `accounts` | `id` (PK), `name`, `type`, `icon`, `color`, `initial_balance`, `include_in_total`, `is_default`, `archived`, `created_at`, `updated_at`, `deleted_at` |
| `users` | `id` (PK), `name`, `email` (único e anulável), `status`, `created_at`, `updated_at`, `deleted_at` |
| `categories` | `id` (PK), `name`, `type` (income/expense), `icon`, `color`, `is_default`, `status`, `created_at`, `updated_at`, `deleted_at` |
| `subcategories` | `id` (PK), `category_id` (FK), `name`, `icon`, `color`, `status`, `created_at`, `updated_at`, `deleted_at` |
| `transactions` | `id` (PK), `account_id` (FK), `to_account_id` (FK anulável), `category_id` (FK anulável), `type` (income/expense/transfer), `amount`, `description`, `notes`, `date`, `recurring_id` (anulável), `subcategory_id` (FK anulável), `status`, `created_at`, `updated_at`, `deleted_at` |
| `recurring_rules` | `id` (PK), `account_id` (FK), `category_id` (FK anulável), `type`, `amount`, `description`, `frequency`, `interval`, `start_date`, `end_date` (anulável), `next_due_date`, `auto_create`, `paused`, `created_at`, `updated_at`, `deleted_at` |
| `budgets` | `id` (PK), `category_id` (FK), `month` (`YYYY-MM`), `limit_amount`, `created_at`, `updated_at`, `deleted_at` |
| `goals` | `id` (PK), `name`, `target_amount`, `saved_amount`, `deadline` (anulável), `color`, `completed`, `created_at`, `updated_at`, `deleted_at` |
| `goal_contributions` | `id` (PK), `goal_id` (FK), `amount`, `note`, `date`, `updated_at`, `deleted_at` |
| `settings` | `key` (PK), `value`, `updated_at` |

Valores monetários (`initial_balance`, `amount`, `limit_amount`, metas e contribuições) são `INTEGER` em **centavos**. Cor é um inteiro ARGB. Datas são `DateTime` no Drift; `settings.value` serializa escalares como texto.

### Tabelas SQL manuais de cartões

Estas tabelas são criadas por `_ensureCreditTables()` com `CREATE TABLE IF NOT EXISTS`; não são classes `Table` do Drift, não aparecem como migrations tipadas e não participam do sync atual.

| Tabela | Campos persistidos |
|---|---|
| `credit_cards` | `id` (PK), `name`, `account_id`, `credit_limit`, `closing_day`, `due_day`, `color`, `active`, `created_at`, `updated_at`, `deleted_at` |
| `purchases` | `id` (PK), `credit_card_id`, `category_id`, `subcategory_id`, `establishment`, `total_amount`, `installment_count`, `installment_amount`, `purchase_date`, `description`, `paid`, `created_at`, `updated_at`, `deleted_at` |
| `purchase_parcels` | `id` (PK), `purchase_id`, `installment_number`, `amount`, `due_date`, `paid`, `paid_at`, `created_at`, `updated_at` |

`transactions` também recebe `credit_card_id` e `purchase_id` por `ALTER/ensureColumn` manual. Esses campos não são declarados na classe Drift `Transactions`, então o gerador não oferece tipos/FKs para eles. A migração de cartão precisa ser consolidada antes de adicionar novas relações nesse domínio.

### Ligações entre registros

```text
accounts ──< transactions (account_id / to_account_id)
accounts ──< recurring_rules
accounts ──< credit_cards (SQL manual)
categories ──< subcategories / transactions / recurring_rules / budgets
goals ──< goal_contributions
credit_cards ──< purchases ──< purchase_parcels
```

`recurring_id`, `credit_card_id`, `purchase_id` e várias referências das tabelas SQL manuais não têm FK declarada no schema atual. `users` não está ligado por FK aos dados financeiros locais.

### Preferências conhecidas em `settings`

Chaves observadas no código: `theme_mode`, `app_pin`, `last_sync_at`, `goal_expense`, `goal_income`, `goal_savings` e `demo_active`. Outras chaves são possíveis porque a tabela é genérica. Carregar o demo apaga a tabela `settings` durante `clearAllData()` e grava novamente apenas `demo_active` junto aos dados semeados.

### Exclusão, transferência e integridade

- Contas, categorias, subcategorias, transações, regras recorrentes, orçamentos, metas e contribuições aceitam `deleted_at`; a lixeira restaura/expurga as entidades compatíveis.
- O editor já registra transferência entre duas contas, valor, data, descrição e nota. Transferência é debitada na origem e creditada no destino, sem contar como renda ou despesa. O app não faz operação bancária PIX nem tem campo dedicado de canal.
- O editor já permite cadastrar manualmente receita/despesa com valor, categoria, data, conta, descrição e nota; os campos para origem do dinheiro e anexo de comprovante ainda não existem.
- Ao carregar demo, o código chama `clearAllData()` e apaga o conteúdo local real, incluindo contas, lançamentos, cartões, parcelas, preferências, tema e PIN; depois cria exemplos. Ao sair, o código limpa os exemplos e volta ao estado inicial, sem restaurar o que havia antes. Há confirmação na interface, mas não isolamento/snapshot.
- Não existem tabela/campos para fontes de receita (Bolsa Família etc.), saldo restrito de benefício CDL, alocação de uma despesa a uma origem, foto/anexo ou OCR de recibo.

## Modo de demonstração: estado atual

- O carregador cria cerca de 2 anos de dados de exemplo; teste de idempotência espera **357 transações**, **5 contas**, **4 metas**, **2 cartões de crédito** e **3 compras**.
- O banco é testado para séries com dados semanais, mensais, anuais e de vários anos.
- Teste de widget visita Início, Transações, Orçamentos, Metas, Recorrentes, Cartões e Categorias.
- Isso prova que dados e parte das telas podem ser explorados em testes Flutter; o painel apareceu no Edge, mas a abertura/recarga continuou instável e cada gráfico ainda não foi validado visualmente.
- **Risco atual:** o demo é destrutivo para o banco local. Não carregá-lo em um perfil com dados reais até existir isolamento do banco de demonstração.
- Não há ainda cenário demo com Bolsa Família, cartão CDL, origem de recursos, Pix anotado ou recibo.
- O botão de carregar demo já existe em Ajustes e nas telas vazias; a pendência é tornar o espaço isolado, preencher os novos casos e comprovar os resultados visíveis.

## Sincronização Supabase observada

`SyncEngine.run()` faz push → pull → push, filtrando por `updated_at` desde `last_sync_at`; conflitos aplicam a linha com atualização posterior (*last-write-wins*). O código lista `accounts`, `categories`, `transactions`, `recurring_rules`, `budgets`, `goals` e `goal_contributions`. A tabela remota precisa aceitar `user_id` e a política RLS deve restringir por `auth.uid()`.

Não aparecem na lista de sync: `users`, `subcategories`, `settings`, `credit_cards`, `purchases` e `purchase_parcels`. Também não há sync implementado para recibos/anexos (ainda inexistentes). A rotina não foi validada contra um projeto Supabase nesta inspeção; configuração local com credenciais ausentes é suportada.

## Pedidos ainda não implementados

- Registro explícito de fontes/recebimentos, incluindo Bolsa Família com valor lançado por período.
- Cartão de benefício CDL/cesta básica com saldo próprio configurável e gastos debitados; não confundir com cartão de crédito parcelado.
- Despesa manual ou pré-preenchida por texto/foto de recibo, com revisão do usuário e anexo local.
- Rastreio de despesa por conta pagadora e origem do dinheiro; o registro genérico de transferência com conta de origem/destino e nota já existe, falta decidir se será necessário marcar o canal “PIX” separadamente.
- Demo integrado contendo esses casos e testes visuais/de consistência para cada fluxo.
- Capturas reais no README, coletadas só com dados demo.
