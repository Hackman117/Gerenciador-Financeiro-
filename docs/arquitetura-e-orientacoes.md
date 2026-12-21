# Arquitetura e orientações do FinaMind

Este documento registra a arquitetura observada no código atual e as decisões de evolução. É uma adaptação das regras de engenharia e documentação dos projetos vizinhos, não uma cópia das stacks Android/Tauri deles.

## Produto e direção

- Gerenciador financeiro pessoal com interface em pt-BR.
- O aplicativo deve funcionar sem conta e sem internet, com dados locais em SQLite.
- Sincronização/autenticação Supabase é opcional e não deve bloquear o uso offline.
- Flutter permite compartilhar a interface entre Android, iOS, web e desktop. Isso atende ao objetivo atual sem separar três produtos (frontend web, API e app móvel).

## Arquitetura atual

```text
Flutter UI (features / ui)
    ↓ Riverpod providers e estado reativo
Aplicação e serviços (controllers / services)
    ↓
Drift + SQLite local ─── Supabase opcional (auth / sync)
```

- Flutter/Dart e Material 3 implementam as telas; `go_router` organiza rotas e proteção de sessão.
- Riverpod injeta o banco e publica streams/futures para as telas.
- Drift mantém as tabelas e os DAOs; os valores monetários são inteiros em centavos.
- `income_sources` mantém fontes de renda nomeadas reutilizáveis; cada receita pode apontar para uma fonte opcional por `income_source_id`. `funding_allocations` liga partes de uma despesa a recebimentos; o banco valida soma exata e disponibilidade. Os relatórios consolidam receita e despesas atribuídas por fonte. O vínculo não é inferido pelo nome da conta.
- `report_service.dart`, `sync.dart` e os modelos de cartão separam alguns serviços e contratos.
- A primeira extração tipada por domínio é `TransactionsDao`, que contém a observação e a gravação básica de lançamentos. `AppDatabase` mantém os métodos de fachada para não exigir migração de todas as telas/providers de uma vez; fontes de renda, alocações, recibos e agregações continuam no banco e devem ser separados por etapas com cobertura própria.
- O banco é criado no bootstrap antes de `runApp`; `main()` também aguarda a conta padrão. Uma falha ou demora nesse caminho impede qualquer tela de aparecer, então inicialização é uma fronteira crítica.
- O carregamento inicial do Panorama inicia leituras Drift independentes juntas com `Future.wait`, enquanto cálculos dependentes (como gastos de orçamento) aguardam seus dados. Isso reduz espera serial no provider; o ganho em Web/WASM ainda precisa ser medido com o tempo instrumentado. O Drift pode serializar execução no executor, então concorrência de futuros não prova paralelismo SQL.
- `totalBalance()` faz uma única agregação SQL no Drift para somar saldo inicial e movimentos de contas ativas incluídas no total; receitas, despesas, transferências e lançamentos removidos mantêm os mesmos sinais/regras. O teste instrumentado com `QueryInterceptor` exige exatamente uma consulta para quatro contas, sem alegar um ganho de tempo de navegador ainda não medido.
- O modo demo usa banco Drift separado (`finamind_demo`). `DemoDatabase` tem subtipo próprio porque o aviso Drift de múltiplas instâncias conta pelo tipo Dart, sem comparar o nome físico; a classe distinta evita a mensagem heurística sem desligar avisos do runtime. A seleção atual (`demo` ou `real`) fica na configuração do banco primário e o bootstrap restaura o banco escolhido; preservar os dados fictícios não significa reativar o modo após a pessoa sair.
- A lista de compras usa `shopping_list_items` no Drift, funciona offline, mantém quantidade e marcação por item e entra no sync opcional sob RLS. Itens não criam transações financeiras automaticamente; a pessoa registra a despesa separadamente após a compra.
- Em Edge isolado, o build Web release mostrou Panorama, Cartões e Transações; após recarregar com o demo selecionado, o Panorama reapareceu com os mesmos dados. O fluxo Flutter debug em `127.0.0.1:8773` também mostrou o dashboard demo e persistiu os valores após Ctrl+R, mas demorou cerca de 35 s, exibindo primeiro branco e depois o progresso de inicialização. A causa da espera continua aberta entre carregamento do debug/WASM, abertura dos bancos e queries do dashboard. A porta antiga `127.0.0.1:8767` segue sem resposta HTTP confiável.
- Num BrowserContext limpo, sem `localStorage`, o mesmo build Web release chegou ao Panorama vazio e mostrou o botão de carregar exemplos, sem exceções/erros JS capturados. A captura fica em `docs/screenshots/first-run-demo-entry.png`; essa evidência cobre o build release e não substitui o teste do fluxo debug nem a investigação do servidor Dart em `8767`.
- `lib/data/database.dart` concentra schema, migrações, consultas, escrita e regras de várias áreas. Desde a v9, cartões, compras e parcelas são declarados como tabelas Drift e a migração de registro preserva valores e timestamps em milissegundos. As queries continuam em SQL bruto; substituir consultas e operações aos poucos é o próximo passo, com testes de preservação.
- A camada `features/` é organizada por tela/aba, mas parte da lógica de domínio vive nos DAOs e providers. Antes de criar uma camada `domain` ampla, extrair primeiro regras puras que tenham contrato claro e reutilização real.
- Web inclui `sqlite3.wasm` e `drift_worker.js`. O build web release após adicionar o picker concluiu em 20/12/2026; a persistência da foto após recarga e câmera/galeria precisam de confirmação em navegador/aparelho.

## Avaliação: Flutter ou separar web/API/mobile?

**Recomendação inicial: manter Flutter e corrigir a base; não reescrever agora.** O app tem 38 arquivos Dart de fonte em `lib/` (sem contar os gerados), 24 arquivos de teste e 232 testes completos, sem falhas ou avisos Drift. É um produto de tamanho pequeno a médio, não um monólito que exija migração de stack. Separar React/web + backend + mobile aumentaria linguagens, deploys, autenticação, contratos de API, custos operacionais e superfícies de falha; isso é especialmente desfavorável para um app local-first.

Reavaliar uma separação só se surgir uma necessidade concreta: vários clientes independentes compartilhando regras, colaboração multiusuário em tempo real, APIs públicas, processamento servidor, requisitos de segurança/compliance que não caibam no cliente ou web como produto principal com limitações persistentes de SQLite WASM. Se essa necessidade surgir, primeiro documentar requisitos, protótipo e custo de migração.

### Android e backend

O mesmo app Flutter pode gerar APK Android; isso não exige um “backend mobile” separado. O armazenamento local Drift/SQLite atende ao uso no aparelho. O projeto já tem Supabase opcional para autenticação/sincronização; iniciar um segundo backend Node.js no Vercel agora duplicaria configuração, API, autenticação, conflitos de sync e operação sem resolver um requisito confirmado. Um serviço rodando no PC exigiria PC ligado, rede/VPN, exposição segura e manutenção. Manter essas opções fora do primeiro marco; medir primeiro se a sincronização Supabase existente é insuficiente.

### Receitas, benefícios e origem dos gastos

- Tratar Bolsa Família como uma **origem/receita registrada por recebimento**; o valor é informado/confirmado no mês. R$ 600 e R$ 690 são exemplos fornecidos pelo usuário, não constantes do app nem promessa de valor oficial.
- Tratar o cartão de cesta básica CDL como **conta de benefício** com saldo próprio (ex.: crédito de R$ 100), distinto de cartão de crédito com limite, fatura e parcelas. Cargas e compras são lançamentos da conta; o saldo reativo atualiza quando transações mudam. O tipo identifica a conta, sem declarar que categorias de compra são bloqueadas.
- A tabela Drift `funding_allocations` liga cada parte opcional de uma despesa a um recebimento de receita. A gravação exige soma exata em centavos quando há atribuições, valida saldo disponível e troca parcelas na mesma transação. Transferências Pix entre contas próprias movimentam saldo sem virar renda ou despesa; a observação/descrição fica ligada à transferência.
- Não inferir uma origem só pelo nome da conta, nem somar transferências como receita/despesa. Se a pessoa usar um saldo misturado, a tela deve explicar a atribuição manual da origem para os totais não sugerirem uma rastreabilidade bancária que o app não tem.
- Manter a origem, anexo do recibo e vínculo da transação localmente. Se houver sync, testar política de acesso e exclusão dos anexos separadamente; recibos podem conter dados pessoais.

### Recibo por foto ou texto

- O editor já aceita texto digitado/colado no web e sugere comércio, data e total em centavos através de heurísticas Dart; a pessoa revisa campos e ainda precisa acionar o salvamento da despesa.
- Texto bruto não vai às observações por padrão. A opção explícita salva o texto nas observações e avisa que esse campo pode ser sincronizado com Supabase.
- A foto escolhida é um anexo local opcional na tabela Drift `receipt_attachments`, separada das transações e da lista de tabelas sincronizadas. Há uma imagem de até 8 MB por transação; SQLite BLOB mantém o mesmo contrato em SQLite nativo e web/WASM. O cadastro da transação e a alteração/remoção do anexo são atômicos.
- O picker pode capturar ou selecionar a imagem; o arquivo temporário do plugin é lido imediatamente e seus bytes são gravados no SQLite para persistir após a tela encerrar. No Android nativo, `tesseract_ocr` com modelo português local pode sugerir comércio, data e total. Web e desktop mantêm a entrada manual, sem carregar OCR nem enviar fotos a CDN/serviço.
- Preservar a foto original como anexo local somente quando o usuário escolher anexá-la. OCR não deve confirmar/descontar compra automaticamente; mostrar campos não reconhecidos e erro de leitura de forma clara.
- O modo demo semeia uma foto de cupom explicitamente fictícia, marcada “sem valor fiscal”, em uma despesa de supermercado. O arquivo é um asset local copiado para `receipt_attachments` no banco demo e continua fora do contrato de sincronização.
- A lista de Transações mostra um indicador acessível nas linhas que têm recibo. Um stream de IDs observa a tabela de anexos sem carregar imagem BLOB; ao tocar na linha, a pessoa abre o editor e visualiza/remove a foto. Se a consulta falhar, a tela mostra uma mensagem em português.
- Para um fluxo local-first, avaliar OCR no aparelho via plugin nativo Flutter antes de criar serviço Python/Node remoto. Serviço remoto só se a qualidade exigida não for atingível localmente e após definir consentimento, retenção da imagem, autenticação, custo e proteção de dados.
- Testar separadamente parser de texto, contrato do serviço OCR, confirmação/edição, total em centavos, falha/vazio e anexo. O widget usa OCR falso para confirmar sugestões e ausência de gravação automática; OCR real, qualidade do modelo português e câmera/galeria precisam ser medidos em aparelho Android.

## Melhorias arquiteturais prioritárias

1. Tornar o bootstrap resiliente: mostrar estado de carregamento/erro e não deixar falhas em `initializeDateFormatting`, Drift/WASM ou conta padrão esconderem a interface.
2. Separar o schema Drift por módulos e extrair DAOs/repositórios por área sem mudar comportamento; manter transações e agregações monetárias testadas.
3. Trazer tabelas de cartões para o schema Drift e migrações versionadas; testar criação e atualização a partir de banco real da versão anterior.
4. Separar regras de domínio puras de widgets/DAOs nas áreas em que isso reduz duplicação e possibilita teste determinístico.
5. Formalizar configuração por plataforma: SQLite web/WASM, compartilhamento/arquivos, PDFs, sincronização e PIN têm comportamentos diferentes e precisam de testes por alvo.
6. Definir contratos e conflitos do sync. “Last write wins” precisa de testes de concorrência, relógio, exclusão/restauração e dependências entre linhas.
7. Medir análise, testes e cobertura por plataforma antes de definir gates numéricos; manter testes de widget e adicionar um smoke de inicialização real em web e Android.
8. [x] Criar entidade nomeada para agrupar recebimentos de uma mesma fonte e consolidar relatórios; o vínculo permanece explícito e não é inferido por conta/descrição.
9. Tratar OCR como preenchimento assistido em cliente local e separar o serviço remoto apenas se a validação demonstrar necessidade.

## Identidade visual

- A paleta atual usa verde `#0E9F6E`, superfícies claras/escuras e cores semânticas de receita, despesa, transferência e alerta (`lib/core/theme/app_theme.dart`).
- O shell de desktop/mobile e o favicon/manifest PWA exibem o símbolo FinaMind. O ícone do shell é um `CustomPainter` pequeno que replica a forma simples do SVG sem adicionar uma biblioteca de parsing vetorial; os recursos Android têm VectorDrawable/adaptive icon, e o catálogo iOS inclui PNGs RGB dimensionados conforme `Contents.json`. Android não foi compilado por pendência dos termos NDK; o build iOS requer Xcode/macOS e não foi medido neste Windows.
- Revisar contraste, escala tipográfica, cores de gráficos e consistência entre tema claro/escuro antes de alterar valores globais.
- A marca deve funcionar em tamanhos pequenos (favicon, ícone, avatar e cabeçalho) e não depender de texto rasterizado.
- Registrar a decisão visual e apontar assets no README e no app; não substituir assets de plataforma às cegas.

## Fluxo de implementação

Critério observável → teste de regressão (Red) → menor correção (Green) → análise/testes focados → revisão de diff → atualização de docs. Em migrações, preservar dados é parte do critério. Para UI, afirmar texto/estado visível e interação; para serviços, sucesso, falha e estado após falha; para banco, constraints, transações e migrações.

## Referências de engenharia adaptadas

Foram comparados `AGENTS.md`, `docs/PROJECT_RULES.md`, `docs/testing/regra-obrigatoria-de-testes.md` e `README.md` do SOAA (Tauri/Rust/React), além de `AGENTS.md`, `docs/git-commits-akita.md`, a regra de testes e `README.md` do app de treino (Kotlin/Compose). Foram trazidos para o Flutter: tarefa delimitada, preservar dados, TDD quando o comportamento muda, testes por camada, erros visíveis, documentação viva e revisão do staged diff antes de publicar. A regra de 100% de cobertura do SOAA e os gates Gradle/Kotlin do treino não são transferidos: este app ainda precisa medir sua linha de base por cobertura.

## Reuso open source

Antes de ampliar uma função ou trazer dependência, consulte docs/pesquisa-open-source.md: registre referências e revisão/versão, licença, manutenção, segurança, testes e compatibilidade com a stack. Prefira adaptar um padrão pequeno em vez de importar um app inteiro. Não copie código sem revisar origem e obrigações de licença. A pesquisa documentada de sincronização mantém o SDK oficial Supabase como referência e não recomenda dependência adicional neste momento.
