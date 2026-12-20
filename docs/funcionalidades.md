# Funcionalidades e mapa de dados do FinaMind

Inventário revisado em 20/12/2026 pelo código, testes e compilação web release. `flutter test` e compilação não substituem a validação em navegador limpo, aparelho ou projeto Supabase real.

## Áreas e comportamento

| Área | O que o app oferece | Evidência disponível |
|---|---|---|
| Início | Saldo, receitas/despesas, gráficos de categorias e meses, movimentações e acesso ao demo | Testes de banco e smoke de widgets |
| Transações | Receita, despesa, transferência, filtros, edição, fonte nomeada, atribuição manual por recebimento e recibo em texto/foto | Testes de valores, saldo, parser, atribuições, anexo e interface |
| Contas | Contas comuns e tipo benefício; saldo reativo a cargas, compras e transferências | CRUD/widgets e cálculo de saldo |
| Lista de compras | Itens, quantidade livre, marcar/desmarcar e remover; offline e sync opcional | Testes de persistência, validação, widget e migração |
| Metas | Objetivos de economia e de compra, valor alvo, prazo, contribuições e progresso | Testes de banco, UI e migração |
| Orçamentos e categorias | Limites por categoria/mês, categorias de despesa/receita e subcategorias | Banco e widgets |
| Recorrentes | Regras diárias, semanais, mensais e anuais, vencidas, pausadas e projeção | Testes de banco e smoke de tela |
| Cartões | Cartões de crédito, limite, fechamento, vencimento, compras e parcelas | Testes de compra, faturas, limites e cancelamento |
| Relatórios | Totais por período, gastos atribuídos por recebimento/fonte, parcela sem origem e PDF | Testes de modelo, bytes PDF e smoke de tela |
| Ajustes e conta | Tema, PIN, exportação, login/sync opcional, apagar dados e troca entre demo/real | Cobertura local parcial; Supabase real não verificado |

## Rotas e navegação

- `/` abre o shell com Início, Transações, Orçamentos, Metas, Relatórios, Recorrentes, Contas, Cartões, Categorias, Lista de compras e Ajustes.
- `/nova-transacao` cria lançamento; `/nova-transacao/:id` edita.
- `/entrar` e `/conta` atendem ao login e à conta Supabase opcional.
- Desktop/web largo usa NavigationRail; celular usa gaveta lateral.

## Banco local e migrações

Drift/SQLite é local-first. O schema atual é v9 e inclui `shopping_list_items` (v7), `goals.goal_type` (v8) e declarações tipadas para tabelas de cartões/compras/parcelas (v9). Migração v3→v9 preserva transações existentes; o teste v8→v9 confirma os valores e datas em milissegundos dos dados de cartão. Migrações v1/v2 continuam pendentes.

| Tabela Drift | Conteúdo principal |
|---|---|
| `accounts` | contas, saldo inicial, tipo, padrão, arquivo e datas |
| `users` | perfis locais |
| `categories`, `subcategories` | categorias e organização |
| `income_sources` | fontes de renda nomeadas |
| `transactions` | lançamentos em centavos, conta, categoria, data, nota e fonte opcional |
| `funding_allocations` | parcelas de despesas atribuídas explicitamente a receitas |
| `receipt_attachments` | até uma foto local por transação, até 8 MB; fora da sync |
| `recurring_rules`, `budgets` | regras e limites |
| `goals`, `goal_contributions` | alvos de economia/compra, depósitos e retiradas |
| `settings` | preferências do app e perfil ativo |
| `shopping_list_items` | nome, quantidade livre, nota, comprado e exclusão lógica |

Valores monetários são inteiros em centavos. Quantidade da lista é texto livre para aceitar, por exemplo, “2 kg” ou “6 unidades”; marcar como comprado não lança despesa. O lançamento financeiro é separado para que a pessoa informe o valor pago e a conta corretos.

### Cartões e parcelas

`credit_cards`, `purchases` e `purchase_parcels` ainda são criadas por SQL idempotente fora das tabelas tipadas de Drift e não entram no sync. A migração tipada permanece tarefa aberta; qualquer mudança precisa preservar datas atuais em milissegundos e registros existentes.

## Receita, benefícios e despesas por origem

- Fontes nomeadas agrupam recebimentos. Bolsa Família e outros valores são lançamentos informados/editáveis; exemplos do demo são fictícios.
- A conta benefício CDL tem saldo próprio, distinto de limite/fatura de crédito. A tela não afirma quais compras são aceitas por um benefício oficial.
- A atribuição de despesa a recebimentos é opcional, manual, transacional e em centavos. Quando há atribuição, as partes somam a despesa. O app não deduz origem pelo nome da conta. Despesa sem origem aparece separada como não atribuída.
- Transferências entre contas não viram receita/despesa nem movem atribuições automaticamente. O termo “Pix” na descrição de exemplo não significa integração bancária.

## Recibos

Texto colado/digitado sugere estabelecimento, data e total, que permanecem editáveis. O texto completo só vai às observações após escolha explícita. Foto é salva como BLOB local e excluída das tabelas syncáveis. OCR ainda não está implementado: pacotes multiplataforma foram avaliados em `docs/pesquisa-open-source.md`, sem adoção antes de medir qualidade pt-BR, tamanho de modelos e dependência web/CDN.

## Demonstração

`finamind_demo` é separado do banco financeiro real e pode ser aberto sem conta nem rede. O seed usa **454 transações**, **5 contas ativas** (mais uma arquivada), **5 metas** (inclui duas compras planejadas), **2 cartões ativos** (mais um arquivado) e **4 compras parceladas**, além de relatórios, orçamento, recorrências, Bolsa Família/CDL fictícios, transferências exemplo e alocações.

Testes cobrem idempotência, saldos, atribuições, gráficos/relatórios e as telas principais. A lista de compras inicia vazia; OCR e uma foto de recibo de exemplo não estão no seed.

## Sync opcional

Supabase usa auth, RLS, sync incremental e avisos Realtime; tabelas remotas precisam das migrações SQL versionadas e cada usuário só deve acessar suas linhas. A lista é syncável após sua migração. Fotos permanecem locais. As migrações ainda não foram aplicadas a um projeto real e o isolamento entre duas contas, falha de rede e retomada permanecem não medidos.

## Pendências ambientais e técnicas

- Confirmar persistência e navegação em sessão limpa de Edge/Chrome e anexar capturas reais ao README.
- Validar camera/galeria e recuperação de seleção num Android conectado; esta máquina só expôs Windows, Chrome e Edge.
- Aplicar migrações e testar duas contas Supabase; não há variáveis Supabase configuradas neste ambiente.
- Implementar/avaliar OCR local com recibos pt-BR e revisão antes de salvar.
- Migrar cartões/compras/parcelas para Drift tipado com preservação de dados e testes desde versões antigas.
- Separar `database.dart` por domínio com pequenos passos e testes.
