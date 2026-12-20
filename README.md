<div align="center">

<img src="assets/finamind-logo.svg" alt="FinaMind — logo" width="360" />

### Organize seu dinheiro. Decida com clareza.

**Finanças pessoais em português, com dados locais e sincronização opcional.**

![Flutter](https://img.shields.io/badge/Flutter-multiplataforma-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.13%2B-0175C2?logo=dart&logoColor=white)
![Offline](https://img.shields.io/badge/uso-local--first-SQLite-0E9F6E)
![Testes](https://img.shields.io/badge/testes-Flutter%20test-4B7BEC)
![CI](https://github.com/Hackman117/Gerenciador-Financeiro-/actions/workflows/ci.yml/badge.svg)

</div>

---

> **Estado visual:** build web release aberto no Edge isolado; o modo demonstração foi carregado,
> recarregado e voltou a mostrar os dados fictícios. As imagens abaixo são capturas reais do app,
> sem dados pessoais. Recibos e validação Android seguem pendentes.

## Meta de conclusão

**Meta ativa:** deixar o FinaMind abrindo de forma estável, demonstrável e validado nas plataformas
prioritárias, com documentação e evidências que correspondam ao comportamento real. O trabalho será
considerado concluído quando os critérios abaixo tiverem evidência registrada em [`TAREFAS.md`](TAREFAS.md):

- Web abre e persiste dados após recarga em sessão limpa; Android compila e abre em emulador/aparelho.
- O demo funciona sem conta ou conexão, apresenta dados e gráficos coerentes e mantém isolamento dos dados reais.
- Fluxos principais têm testes de unidade/widget e as migrações/sincronização têm testes de regressão.
- Supabase remoto, isolamento entre contas e reconexão são validados em ambiente de teste; sem credenciais, permanecem explicitamente bloqueados.
- Ícones nativos e capturas/GIF são gerados a partir do app real e revisados; README, arquitetura e tarefas refletem o estado entregue.
- Análise, testes focados e CI passam; defeitos e limites conhecidos ficam resolvidos ou registrados como bloqueios objetivos.

Essa meta continua aberta enquanto qualquer critério estiver sem evidência. O plano priorizado e os bloqueios
estão em [`TAREFAS.md`](TAREFAS.md); itens externos (credenciais, termos/licenças do SDK e ferramentas de captura)
serão registrados como bloqueio, nunca marcados como concluídos por suposição.

## Prévia do produto

O FinaMind reúne o acompanhamento financeiro em um único lugar:

| Visão geral | Lançamentos | Planejamento |
|---|---|---|
| Saldo, entradas e saídas, gráficos por período e movimentações recentes. | Receitas, despesas e transferências entre contas, com filtros e edição. | Orçamentos, metas, recorrências, cartões e relatórios. |

**Panorama no modo demonstração** — dados fictícios, gráficos de gastos e receitas, contas, cartões e atalhos:

![Panorama do FinaMind com dados fictícios e gráficos](docs/screenshots/dashboard-demo.png)

**Outras telas** — cartões de crédito e lançamentos fictícios:

<details>
<summary>Ver cartões e transações</summary>

![Primeira abertura: o perfil vazio oferece carregar dados fictícios](docs/screenshots/first-run-demo-entry.png)

![Cartões de crédito no modo demonstração](docs/screenshots/cartoes-demo.png)

![Lista de transações no modo demonstração](docs/screenshots/transacoes-demo.png)

</details>

As capturas foram feitas no build web release em Edge isolado. A persistência do perfil demo foi
confirmada após recarga. Esta sequência animada alterna entre Panorama, Transações e Cartões:

![Demonstração animada das telas do FinaMind](docs/screenshots/demo-tour.gif)

> A logo e os ícones vetoriais ficam em [`assets/finamind-logo.svg`](assets/finamind-logo.svg) e
> [`web/icons/finamind.svg`](web/icons/finamind.svg). O manifest e o favicon já usam a identidade FinaMind.
> O símbolo também está no cabeçalho móvel e no menu de navegação desktop. Android usa recursos vetoriais nativos
> e ícone adaptativo; build e inspeção no emulador continuam pendentes. O catálogo iOS contém os 15 PNGs
> dimensionados conforme `Contents.json`, sem canal alfa. A compilação e inspeção iOS exigem Xcode e não foram validadas nesta máquina Windows.

# FinaMind — Gerenciador Financeiro Pessoal

App de finanças pessoais feito em Flutter: lance receitas, despesas e transferências, acompanhe
orçamentos, metas e recorrências, controle cartões de crédito com parcelas e gere relatórios em PDF.
**Funciona 100% offline** — a sincronização em nuvem (Supabase) é opcional e só existe no build em
que você informar as credenciais.

- **Plataformas planejadas:** Android (principal), iOS, Web, Windows, macOS, Linux. O suporte real varia por plugin; veja a tabela de validação abaixo.
- **Idioma da interface:** português (BR) — moeda `R$`, datas `dd/MM/yyyy`
- **Sem backend obrigatório:** todo o dado vive num SQLite local no dispositivo

---

## Índice

1. [Recursos](#recursos)
2. [Stack](#stack)
3. [Estrutura do projeto](#estrutura-do-projeto)
4. [Arquitetura e decisões](#arquitetura-e-decisões)
5. [Como rodar](#como-rodar)
6. [Banco de dados e migrações](#banco-de-dados-e-migrações)
7. [Sincronização com Supabase](#sincronização-com-supabase)
8. [Testes e análise estática](#testes-e-análise-estática)
9. [Suporte por plataforma](#suporte-por-plataforma)
10. [Roadmap](#roadmap)
11. [Documentos do projeto](#documentos-do-projeto)

---

## Recursos

> Recursos descritos abaixo estão presentes no código. O inventário de testes e os limites de validação
> visual/plataforma ficam em [`docs/funcionalidades.md`](docs/funcionalidades.md).

Navegação em 11 abas (`NavigationRail` acima de 720px de largura, stack simples no celular):

| Aba | O que faz |
|---|---|
| **Início** | Hero de saldo total, receitas × despesas do mês, donuts por categoria, fluxo dos últimos 6 meses, série de tendência (semana/mês/ano/anos) e últimas movimentações. |
| **Transações** | Lista com busca e filtros; indica linhas com foto de recibo local, que pode ser aberta e removida no editor. Receitas podem ser agrupadas por fonte nomeada e despesas podem atribuir parcelas aos recebimentos usados. |
| **Orçamentos** | Limite de gasto por categoria no mês, com navegação entre meses e barra de consumo. |
| **Metas** | Metas de economia e metas de compra (por exemplo, geladeira ou celular), com valor alvo, prazo opcional, aportes e progresso. Metas mensais de despesa, arrecadação e poupança. |
| **Relatórios** | Preview do relatório por período (semana, mês, 6 meses, 1 ano, tudo) e exportação em **PDF** com gráficos. |
| **Recorrentes** | Regras diária/semanal/mensal/anual com intervalo, geração dos vencidos, pausa e previsão de saldo. |
| **Contas** | Corrente, poupança, dinheiro, crédito, investimento, carteira, digital e benefício — com saldo inicial/atual, conta padrão e arquivamento. Cargas e compras atualizam o saldo do benefício sem criar fatura de crédito. |
| **Cartões** | Cartões com limite, dia de fechamento e de vencimento; consumo do limite, compras parceladas e fatura por parcela. |
| **Categorias** | Categorias de despesa e receita (15 já semeadas no primeiro uso) e subcategorias opcionais. |
| **Lista de compras** | Itens e quantidades salvos localmente; marque o que já colocou no carrinho e remova o que não precisa. A sincronização entre aparelhos é opcional e exige o schema Supabase correspondente. |
| **Ajustes** | Tema (auto/claro/escuro), bloqueio por PIN, exportar CSV e PDF, login/sync e apagar todos os dados. |

Também: **lixeira** com soft delete e restauração, **trava por PIN** na abertura, telas de
autenticação (`/entrar`, `/conta`) e criação rápida por FAB (`/nova-transacao`).

> **Modo demonstração:** os exemplos ficam no banco local `finamind_demo`; sair do demo volta ao
> banco financeiro principal sem sobrescrevê-lo. Bolsa Família e CDL usam valores ilustrativos, sem
> afirmar que representam um benefício oficial. A escolha do perfil é restaurada ao reabrir o app;
> sair do demo grava o retorno ao perfil real e mantém os exemplos guardados.
> O perfil demo também inclui uma foto de cupom marcada como fictícia e sem valor fiscal, anexada a
> uma despesa de supermercado. O arquivo fica no banco demo local e não é enviado ao Supabase.
>
> ![Cupom fictício do perfil demo, identificado como sem valor fiscal](assets/demo/receipt-ficticio.png)
> Em despesas, é possível atribuir partes exatas a
> recebimentos registrados; essa atribuição é manual e não é inferida da conta pagadora. Relatórios
> mostram gastos por recebimento e gastos sem origem. Fontes de renda nomeadas agrupam vários recebimentos no relatório. Texto e foto de recibo são opcionais: no Android, OCR local pode sugerir comércio, data e valor para revisão. A foto permanece no banco local e não é sincronizada. OCR não salva a transação automaticamente e ainda precisa de validação em aparelho Android real.

## Stack

| Papel | Biblioteca |
|---|---|
| UI / SDK | Flutter stable; ambiente validado: **3.50.3 / Dart 3.14.3** (`sdk: ^3.13.5`) |
| Estado e injeção | `flutter_riverpod` 3 |
| Roteamento | `go_router` 18 (com redirect de autenticação) |
| Persistência | `drift` 2 + `drift_flutter` (SQLite) |
| Gráficos | `fl_chart` 1 |
| Nuvem e auth | `supabase_flutter` 2 |
| PDF | `pdf` + `printing` |
| Export CSV | `share_plus` + `path_provider` (as linhas são montadas na mão; `csv` está no pubspec mas não é importado em lugar nenhum) |
| Datas e moeda | `intl` (locale `pt_BR`) |
| Identificadores | `uuid` (id textual em todas as tabelas) |
| Geração de código | `build_runner` + `drift_dev` |
| Lints | `flutter_lints` 6 |

## Estrutura do projeto

```
lib/
  main.dart                 bootstrap: abre o banco, garante a conta padrão, sobe o ProviderScope
  app.dart                  MaterialApp.router + tema + PinLockGate + rotas
  core/
    theme/app_theme.dart    Material 3, claro e escuro, paleta e gradientes (AppColors)
    utils.dart              Formats (moeda/datas), CategoryIcons, AccountIcons
  data/
    database.dart           schema do drift + todo o DAO (queries, agregações, mutações)
    database.g.dart         código gerado pelo build_runner — não editar
    providers.dart          providers Riverpod (streams, FutureProviders, tema)
    auth_service.dart       contrato AuthService + implementação Supabase
    sync.dart               SupabaseService + SyncEngine (push/pull last-write-wins)
    report_service.dart     modelo ReportData + montagem do PDF
    credit_models.dart      CreditCard, Purchase, PurchaseParcel, CreditCardUsage
  features/                 uma pasta por aba, com a(s) tela(s) e seus sheets
  ui/
    common.dart             AppCard, EmptyState, MoneyField, showAppSheet, confirmDialog…
    charts.dart             donuts, barras de fluxo e linha de tendência
    report_render.dart      os mesmos gráficos desenhados para virar imagem no PDF
test/                       banco, contas, cartões/parcelas, auth e smoke de widget
android/ ios/ web/ linux/ macos/ windows/   runners nativos
```

## Arquitetura e decisões

**Dinheiro é sempre `int` em centavos.** `Formats.money(123456)` → `R$ 1.234,56`. Nenhuma coluna
monetária usa `double`, para a soma não acumular erro de arredondamento. A digitação passa por
`MoneyField`, que formata enquanto o usuário escreve (`1.234,56`) e devolve centavos em `centsOf`.

**Exclusão lógica nas entidades financeiras.** Contas, categorias, lançamentos, regras, orçamentos,
metas e contribuições usam `deleted_at`; a lixeira restaura (`deleted_at = NULL`) ou expurga.
Preferências e parcelas de compra não têm `deleted_at`. A exclusão sincronizável precisa chegar à
nuvem como update, senão outro dispositivo pode recriar o registro.

**Camadas.** Tela → `ref.watch(provider)` → `AppDatabase` (DAO). Nenhum SQL solto dentro de widget,
e as agregações (saldo, gasto por categoria, série temporal) ficam no `database.dart` — com
`customSelect` quando o SQL resolve melhor que o Dart.

**Reatividade.** Streams do drift (`watchAccounts`, `watchTransactions`, `watchBudgets`…) alimentam
`StreamProvider`s, então as telas se atualizam sozinhas depois de qualquer escrita.

**Roteamento protegido.** O `routerProvider` reconstrói o `GoRouter` quando `authControllerProvider`
muda, para o `redirect` reavaliar `/conta` (exige sessão) e `/entrar` (bloqueia quem já entrou).

**Sessão espelhada localmente.** A tabela `users` guarda o perfil no SQLite; a sessão real vem do
Supabase. Sem rede o app continua funcionando com os dados locais.

## Como rodar

Pré-requisito: [Flutter](https://docs.flutter.dev/install) no channel `stable` com Dart 3.13 ou superior.

```bash
flutter pub get

# gera lib/data/database.g.dart — obrigatório na primeira vez e depois de mexer no schema
dart run build_runner build --delete-conflicting-outputs

# rodar
flutter run -d windows     # desktop (requer Visual Studio com o workload de C++)
flutter run -d edge        # web no Microsoft Edge (SQLite usa WASM no navegador)
flutter run -d chrome      # web no Google Chrome
flutter run -d android     # aparelho ou emulador Android
```

Build de produção:

```bash
flutter build apk --release       # Android
flutter build windows --release   # Windows
flutter build web --release       # Web
```

### Configuração via `--dart-define`

Nenhuma chave fica no código — `AppConfig` lê do ambiente de compilação:

```bash
flutter run --dart-define=SUPABASE_URL=https://SEU-PROJETO.supabase.co \
            --dart-define=SUPABASE_ANON_KEY=sua-anon-key
```

Sem essas duas variáveis, `AppConfig.hasSupabase` é `false`: as telas de login e sync informam que a
nuvem está desativada e o app roda apenas com o SQLite local. Esse é o comportamento padrão do
repositório — clonar e rodar funciona sem configurar nada.

## Banco de dados e migrações

Schema em `lib/data/database.dart` (`schemaVersion = 9`):

| Tabela | Conteúdo |
|---|---|
| `accounts` | conta, tipo, ícone, cor, saldo inicial, `include_in_total`, `is_default`, `archived` |
| `categories` / `subcategories` | tipo despesa/receita, ícone, cor, `status` ativo/inativo |
| `income_sources` | fontes nomeadas de recebimentos, como benefício ou salário |
| `transactions` | tipo (`income`/`expense`/`transfer`), valor em centavos, data, fontes e vínculos |
| `funding_allocations` | parcelas de uma despesa atribuídas explicitamente a uma ou mais receitas, em centavos |
| `receipt_attachments` | foto opcional local da transação, excluída da sincronização |
| `shopping_list_items` | itens, quantidade, observação e estado de compra; local por padrão e sincronizável quando Supabase estiver configurado |
| `recurring_rules` | frequência, intervalo, `start_date`, `next_due_date`, `auto_create`, `paused` |
| `budgets` | limite por categoria por mês (chave `YYYY-MM`) |
| `goals` / `goal_contributions` | metas de poupança/compra e aportes |
| `goals.goal_type` | `savings` ou `purchase`; metas antigas migram como `savings` |
| `settings` | chave/valor: `theme_mode`, `app_pin`, `last_sync_at`, `goal_expense`, `goal_income`, `goal_savings` |
| `credit_cards` / `purchases` / `purchase_parcels` | tabelas Drift tipadas desde a versão 9; migração aditiva preserva as tabelas e timestamps existentes |

`MigrationStrategy`: o `onCreate` cria tudo, semeia as 15 categorias padrão e garante a conta
"Carteira"; o `onUpgrade` adiciona colunas e tabelas conforme a versão de origem
(`_ensureCreditTables` roda nos dois casos por ser idempotente).

Para alterar o schema: incremente `schemaVersion`, trate o `onUpgrade` e rode `build_runner` de novo.

## Sincronização com Supabase

`SyncEngine.run()` (em `lib/data/sync.dart`) faz push → pull → push usando o timestamp de
`updated_at`, com resolução **last-write-wins**, e grava `last_sync_at` como marcador incremental —
a próxima rodada só troca o que mudou desde então.

Tabelas sincronizadas, na ordem de aplicação (respeitando as FKs):
`accounts`, `categories`, `transactions`, `recurring_rules`, `budgets`, `goals`,
`goal_contributions`.

Cada linha sobe com `user_id`, então o isolamento por usuário precisa existir no backend: crie as
tabelas no Supabase com **RLS** e políticas que liberam apenas `auth.uid() = user_id` em select,
insert e update. `credit_cards`, `purchases` e `purchase_parcels` ainda **não** participam do sync.

## Testes e análise estática

```bash
flutter test                    # unitários + widget
flutter test --coverage
flutter analyze                 # lints do flutter_lints
dart run build_runner build     # regenerar o código do drift
```

Os testes em `test/` cobrem banco e dinheiro, contas, transações, lista de compras, categorias, botões/widgets,
cartões e parcelas, autenticação/rotas, recorrências/metas, relatórios, dados de demo e smoke das
telas. Após integrar OCR, o [GitHub Actions](https://github.com/Hackman117/Gerenciador-Financeiro-/actions/runs/50654879947) passou a análise, a suíte completa e o build Web. Localmente, os quatro testes do serviço e o teste widget focado passaram; a suíte completa local parou no primeiro caso de shell até o timeout de 120 s. `flutter analyze --no-pub` examinou o projeto sem erros de compilação e listou 61 informações/depreciações. A linha de base estrutural medida anteriormente foi **52,54%** (não mede qualidade das regras). O inventário por
área está em [`docs/funcionalidades.md`](docs/funcionalidades.md), e a linha de base em
[`docs/testing/regra-obrigatoria-de-testes.md`](docs/testing/regra-obrigatoria-de-testes.md).

Os testes de banco usam `AppDatabase.forTesting` com executor em memória — nada toca o SQLite real.

## Suporte por plataforma

| Plataforma | Estado | Observação |
|---|---|---|
| Android | alvo principal | `applicationId` e `namespace` = `com.finamind.finamind`; executar em aparelho/emulador ainda precisa de validação nesta cópia |
| iOS / macOS | não validado aqui | requer Xcode; não é possível compilar a partir do Windows |
| Windows desktop | depende do ambiente | requer *Desktop development with C++* (MSVC, CMake, Windows SDK) no Visual Studio e suporte a symlinks/Developer Mode |
| Web | build de produção compilado; runtime instável nesta máquina | `sqlite3.wasm` e `drift_worker.js` estão em `web/`; o Edge exibiu o shell uma vez, mas uma recarga ficou carregando. Persistência após reabrir ainda não foi validada. OCR não é habilitado na Web. |
| OCR Android | implementação local, não validada em aparelho | Tesseract com modelo português incluído no app; sugere campos para revisão e não grava transações sozinho. |

## Roadmap

- [x] Isolar o modo demo em banco separado; carregar e sair preservam o perfil real (coberto por testes).
- [x] Declarar `credit_cards`, `purchases` e `purchase_parcels` como tabelas Drift tipadas na versão 9; a substituição gradual de queries SQL e a validação de bancos históricos seguem pendentes.
- [x] Atribuir despesas a recebimentos no editor, carregar exemplos no demo e mostrar gastos por recebimento/sem origem em relatório e PDF; ver testes focados em `TAREFAS.md`.
- [x] Adicionar entidade de fonte nomeada para consolidar recebimentos e gastos atribuídos; anexar foto local e sugerir campos por OCR local Android. Validação em aparelho e migrações no Supabase real seguem pendentes.
- [ ] Paginação real na tela de transações — hoje o stream tem teto de 500 linhas e a busca filtra em Dart.
- [ ] Validar inicialização e persistência Drift/WASM no Edge e Chrome em sessão limpa e após recarga.
- [ ] Reabrir a trava de PIN ao voltar para o app (hoje só bloqueia na abertura).
- [ ] Sugerir categoria a partir da descrição já usada (o DAO expõe `recentDescriptions`).

## Documentos do projeto

| Documento | Conteúdo |
|---|---|
| [Regras para agentes](AGENTS.md) | fluxo de trabalho, preservação de dados e gates |
| [Commits e push](docs/git-commits-akita.md) | convenção de commits e verificações antes de publicar |
| [Arquitetura e orientações](docs/arquitetura-e-orientacoes.md) | desenho atual, avaliação de Flutter e prioridades de evolução |
| [Funcionalidades e mapa de dados](docs/funcionalidades.md) | telas, rotas, tabelas e estado real das funções |
| [Estratégia de testes](docs/testing/regra-obrigatoria-de-testes.md) | evidência por camada e linha de base |
| [Tarefas](TAREFAS.md) | funcionamento observado, bloqueios e próximos passos |

---

Feito com Flutter. Os dados são locais por padrão; a sincronização só ocorre quando configurada e iniciada pelo usuário. Exportações podem ser compartilhadas pela ação de exportar.

## Pesquisa open source

As decisões de reuso e dependências estão registradas em [docs/pesquisa-open-source.md](docs/pesquisa-open-source.md), incluindo compatibilidade, licença, manutenção e segurança.
