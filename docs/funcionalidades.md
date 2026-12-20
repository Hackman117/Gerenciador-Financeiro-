# Funcionalidades e mapa de dados do FinaMind

Inventário revisto em 20/12/2026 após teste e abertura do build web release recompilado. “Implementado no código/testado” não quer dizer que cada plataforma ou fluxo Supabase real foi validado.

## O que está implementado

| Área/tela | Comportamento encontrado no código | Cobertura encontrada |
|---|---|---|
| Início | Saldo, entradas/saídas do mês, gastos por categoria, série mensal e movimentações recentes | Widget smoke para saldo, gastos e recentes; séries do banco em teste |
| Transações | Receita, despesa, transferência entre contas, edição, busca e filtros; fontes nomeadas, atribuição explícita de gasto, texto revisável e foto local opcional de recibo | Testes de valores, saldo, filtros, ordenação, exclusão, atribuição, parser, anexos e preenchimento revisável |
| Contas | Contas corrente, poupança, dinheiro, crédito, investimento, carteira, digital e benefício; saldo inicial, arquivamento e padrão. Cargas e compras são lançamentos comuns da conta, sem limite/fatura de crédito. | CRUD/widget e saldo de benefício após carga/compra testados; saldo reativo escuta alterações em contas e transações |
| Categorias | Despesa/receita, seed inicial e subcategorias; ativar/desativar e lixeira | Banco e telas cobertos em testes existentes |
| Orçamentos | Limite por categoria/mês e consumo | Banco e tela smoke |
| Metas | Metas de economia, aportes/resgates e metas mensais | Banco e tela smoke |
| Recorrentes | Regras diária/semanal/mensal/anual, pausa, geração vencida e projeção de saldo | Vários limites e estados testados no banco; tela smoke |
| Cartões de crédito | Limite, fechamento/vencimento, compras e parcelas em aberto, cartão ativo/inativo | Dois cartões, compras, parcelas, cancelamento e uso testados |
| Relatórios | Séries por período e exportação/geração PDF; recalcula quando troca o banco ativo | Modelo e bytes de PDF testados; tela smoke e regressão de troca para demo |
| Ajustes | Tema, PIN, exportações, Supabase opcional e apagar dados | Parte das telas/ações testada; PIN ao retornar ao app consta como limitação no README |
| Modo demo | `DemoData.load/clear`; dados fictícios, contas, lançamentos, orçamento, metas, recorrentes, cartões e compras | Idempotência, saldo, séries, limpeza e percurso parcial de telas testados |
| Login/sync | Supabase opcional por `--dart-define`; uso local sem credenciais; alocações seguem a ordem de sync depois das transações | Auth controller/rotas com fake service; sync não validado contra backend nesta sessão |

## Rotas

- `/` abre o shell com dez áreas: Início, Transações, Orçamentos, Metas, Relatórios, Recorrentes, Contas, Cartões, Categorias e Ajustes.
- `/nova-transacao` abre o formulário com atalho de receita/despesa.
- `/nova-transacao/:id` edita lançamento existente.
- `/entrar` e `/conta` são protegidas por estado de autenticação.

## Dados persistidos e relacionamentos

O SQLite é local e abre com o nome `finamind`; na Web, Drift usa `sqlite3.wasm` e `drift_worker.js` e persiste no armazenamento do navegador. O schema Drift está na versão **6**, com migração aditiva v3→v6 testada. Os nomes de coluna abaixo são os nomes físicos derivados do código Dart, salvo quando marcados como SQL manual.

### Tabelas declaradas no Drift

| Tabela | Campos persistidos |
|---|---|
| `accounts` | `id` (PK), `name`, `type`, `icon`, `color`, `initial_balance`, `include_in_total`, `is_default`, `archived`, `created_at`, `updated_at`, `deleted_at` |
| `users` | `id` (PK), `name`, `email` (único e anulável), `status`, `created_at`, `updated_at`, `deleted_at` |
| `categories` | `id` (PK), `name`, `type` (income/expense), `icon`, `color`, `is_default`, `status`, `created_at`, `updated_at`, `deleted_at` |
| `subcategories` | `id` (PK), `category_id` (FK), `name`, `icon`, `color`, `status`, `created_at`, `updated_at`, `deleted_at` |
| `income_sources` | `id` (PK), `name`, `created_at`, `updated_at`, `deleted_at`; nomes ativos duplicados são rejeitados sem diferenciar maiúsculas/minúsculas |
| `transactions` | `id` (PK), `account_id` (FK), `to_account_id` (FK anulável), `category_id` (FK anulável), `income_source_id` (FK anulável), `type` (income/expense/transfer), `amount`, `description`, `notes`, `date`, `recurring_id` (anulável), `subcategory_id` (FK anulável), `status`, `created_at`, `updated_at`, `deleted_at` |
| `receipt_attachments` | `transaction_id` (PK/FK com cascade), `image_bytes` (BLOB local), `mime_type`, `created_at`; uma imagem até 8 MB, nunca enviada ao Supabase |
| `funding_allocations` | `id` (PK), `expense_transaction_id` (FK), `income_transaction_id` (FK), `amount` (centavos), `created_at`, `updated_at`, `deleted_at` |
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
income_sources ──< transactions (income_source_id)
accounts ──< transactions (account_id / to_account_id)
transactions (expense) ──< funding_allocations >── transactions (income)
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
- O editor registra transferência manual entre duas contas, valor, data, descrição e nota. “Pix” na descrição/nota é apenas uma identificação da movimentação informada pela pessoa; não representa operação bancária, confirmação de pagamento nem integração PIX. Transferência é debitada na origem e creditada no destino, sem contar como renda ou despesa. Não há campo dedicado de canal porque o fluxo atual só precisa distinguir transferência interna; rever se surgir necessidade de filtrar meios de pagamento ou importar extrato.
- O editor aceita atribuir zero ou mais recebimentos a uma despesa; quando preenchidos, valores positivos em centavos devem somar exatamente o gasto e não exceder o disponível na receita. Saldo misturado pode ficar sem origem. Nota e conta pagadora continuam independentes.
- Texto de recibo pode sugerir comércio, data e total em centavos; campos permanecem editáveis e nada é gravado sem a ação normal de salvar a despesa. O texto bruto só é mantido em observações quando a pessoa marca a opção, e observações podem participar do sync. Foto opcional é armazenada localmente em tabela Drift separada, não participa do sync e pode ser removida ao editar. OCR segue pendente.
- O demo usa um banco local separado `finamind_demo`; alternar entre demo e principal preserva os dados reais. O botão de Ajustes carrega os dados fictícios nesse perfil separado.
- Fontes nomeadas agrupam recebimentos recorrentes. O relatório consolida total recebido por fonte e despesas atribuídas aos recebimentos dessa fonte; entradas sem fonte continuam válidas e ficam fora desses totais. Transferências entre contas não movem automaticamente atribuições.

## Modo de demonstração: estado atual

- O carregador cria cerca de 2 anos de dados de exemplo; teste de idempotência espera **454 transações**, **6 contas incluindo uma arquivada**, **4 metas**, **2 cartões ativos e 1 arquivado**, e **4 compras**.
- O banco é testado para séries com dados semanais, mensais, anuais e de vários anos.
- Testes de widget visitam Início, Transações, Contas, Orçamentos, Metas, Recorrentes, Cartões, Relatórios, Categorias e Ajustes.
- O demo inclui Bolsa Família e CDL com valores fictícios, compras do benefício, transferências anotadas como Pix e dois cartões ativos. No build web release da cópia Git, Início e Relatórios exibiram os totais de dezembro; o perfil demo separado foi carregado no navegador.
- Recibos e capturas permanentes para o README continuam pendentes; o demo já contém atribuições por recebimento e os testes verificam o total.

## Sincronização Supabase observada

`SyncEngine.run()` faz push → pull → push, filtrando por `updated_at` desde `last_sync_at`; conflitos aplicam a linha com atualização posterior (*last-write-wins*). O código lista `accounts`, `categories`, `subcategories`, `transactions`, `funding_allocations`, `recurring_rules`, `budgets`, `goals` e `goal_contributions`. Migrações remotas de alocações e fontes nomeadas foram adicionadas, mas ainda não aplicadas/validadas contra projeto real. As tabelas remotas restringem linhas por `user_id` e política RLS.

Não aparecem na lista de sync: `users`, `subcategories`, `settings`, `receipt_attachments`, `credit_cards`, `purchases` e `purchase_parcels`. A foto do recibo permanece no banco local de cada perfil e não acompanha a transação para outro aparelho. A rotina não foi validada contra um projeto Supabase nesta inspeção; configuração local com credenciais ausentes é suportada.

## Pedidos ainda não implementados

- Entidade nomeada e consolidação de fontes implementadas localmente; falta aplicar e validar a migração Supabase real e testar isolamento entre contas.
- Integrar OCR assistido em Android/iOS, com revisão antes de salvar, e incluir uma imagem fictícia no seed de demonstração.
- Testar migrações locais v1/v2 e aplicar/verificar as migrações Supabase em projeto real.
- Demonstrar OCR local e recibo com revisão, privacidade e testes de falha.
- Aplicar e validar a migração remota de alocações em projeto Supabase real; testes locais não validam RLS no servidor.
- Capturas reais no README, coletadas só com dados demo.
- Capturas reais no README, coletadas só com dados demo.
