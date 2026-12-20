# Tarefas do FinaMind

Lista viva para continuarmos por etapas. `[x]` significa concluído com a evidência descrita; `[ ]` significa aberto. Não marcar tarefa concluída só porque o build compilou.

## Situação observada

- **App / primeira abertura:** o debug do Flutter no Edge falhou ao conectar o cliente de depuração por WebSocket, deixando recursos Dart em `ERR_CONNECTION_REFUSED`. O build web release servido em `http://localhost:8766` abriu o FinaMind; o painel foi visto e a demonstração foi carregada e encerrada visualmente.
- **Inicialização:** `main()` agora mostra uma tela de progresso antes de aguardar locale e banco. Após 30 segundos ou erro, oferece mensagem e nova tentativa. Isso evita uma página branca silenciosa, mas o defeito específico do servidor de debug/WebSocket continua sendo investigado. O Drift web ainda usa `sqlite3.wasm`/`drift_worker.js`.
- **Testes:** `flutter test --no-pub` passou com **159 testes, 0 falhas**; após a proteção visual da sincronização demo, `test/screens_smoke_test.dart` passou com **12 testes, 0 falhas**. `flutter analyze --no-pub` encontrou **52 itens informativos/deprecation, sem erros**. Cobertura estrutural continua **não medida**.
- **Código:** `lib/data/database.dart` concentra schema e operações de muitas áreas; tabelas de cartão usam SQL fora do schema Drift.
- **Docs:** a estrutura para regras, arquitetura, testes, inventário, README e tarefas foi criada/adaptada dos projetos vizinhos. O README já aponta os assets WASM/worker presentes em `web/` e não os descreve como ausentes.
- **Marca/UI:** paleta atual é verde `#0E9F6E` com temas claro/escuro. Logo SVG, favicon, manifest e README usam a identidade FinaMind; a marca ainda não está integrada aos ícones nativos nem ao cabeçalho do app. Capturas reais com dados de demo seguem pendentes.
- **Segurança do demo:** a demonstração agora usa o banco separado `finamind_demo`; alternar entre demo e perfil real não apaga nem sobrescreve os dados reais. Os exemplos não exigem contas integradas, credenciais ou conexão externa. O demo fica persistido localmente para abrir novamente.
- **Recuperação do dashboard:** a consulta agora tem limite de 20 segundos, mostra mensagem pt-BR e botão “Tentar novamente” em caso de falha/tempo excedido. Teste de widget confirma erro → nova tentativa → painel. Ainda falta identificar e corrigir a causa de qualquer timeout real.
- **Transferências:** o código já aceita transferência entre contas, conta de origem/destino, valor, data, descrição e notas. Ainda não existe um canal de pagamento PIX separado nem rastreio de origem de renda para despesas.

## Próxima sequência

### P0 — abrir e ver o app

- [x] Compilar o build web release; a execução compilou nesta máquina em 19/12/2026.
- [x] Confirmar que o servidor local serviu a aplicação e que o Edge mostrou o shell/painel pelo menos uma vez.
- [x] Reproduzir a espera transitória ao atualizar o Edge: o próximo quadro mostrou o painel; travamento persistente ainda não reproduzido.
- [ ] Abrir sessão limpa e guardar console/logs do navegador sem ruído de extensão.
- [ ] Instrumentar e diagnosticar `dashboardProvider` (queries agregadas e `.first` das streams) e conexão Drift/WASM; identificar por que o cliente debug falha via WebSocket no Edge.
- [x] Garantir um primeiro quadro visível durante inicialização, com loading, erro recuperável e timeout; testes de widget cobrem progresso, falha, nova tentativa e timeout.
- [ ] Fazer abertura estável em duas sessões/recargas no Edge usando o fluxo debug e comparar com o build release.
- [x] Expor erro recuperável em pt-BR no dashboard, limite de 20 s e teste de regressão com nova tentativa.
- [ ] Validar Android com SQLite nativo no emulador/aparelho para comparar o comportamento com Web/WASM.

### P1 — qualidade e arquitetura

- [x] Validar alterações: suíte completa com 159 testes passou e smoke atualizado das telas passou com 12 testes.
- [ ] Rodar `flutter test --coverage` e documentar a linha de base real.
- [ ] Testar migrações de bancos v1/v2 para v3; documentar que cartões são SQL manual e não têm migração de schema versionada pelo Drift.
- [ ] Trazer cartões, compras e parcelas para tabelas Drift versionadas com migração aditiva e testes de preservação.
- [ ] Extrair schema/DAOs por domínio gradualmente, iniciando pelo domínio de transações; preservar API, centavos e transações atômicas.
- [ ] Medir comportamento offline, Supabase sem credenciais, falha de rede, conflito/last-write-wins e exclusões/restauração.
- [ ] Criar smoke real de Web/WASM e Android; marcar plataforma/plugin não testado como “não medido”.
- [ ] Estabelecer CI com análise, testes e build web após obter um checkout Git e revisar o custo no ambiente atual.

### P2 — apresentação do produto

- [ ] Tirar capturas reais depois de o demo seguro estar completo: painel com gráficos, transações, contas, dois cartões, benefícios, recibos e telas móveis.
- [ ] Salvar capturas sem dados pessoais em `docs/screenshots/`; inserir no README com legenda e tamanho adequado.
- [ ] Integrar a marca no shell/cabeçalho e nos ícones nativos Android/iOS após validar redução, contraste e transparência.
- [ ] Rever cores, tipografia, gráficos, estados vazios e o widget/componente apontado pelo usuário em Edge e Android; definir exatamente qual widget na revisão visual.
- [ ] Fechar README com funcionalidades implementadas, setup, plataformas verificadas, screenshots, testes, limites e links aos documentos.
- [x] Criar primeira logo SVG e integrar no README, favicon e manifest web.
- [x] Documentar a avaliação inicial: manter Flutter local-first; não criar Node/Vercel ou servidor no PC sem requisito comprovado.

### P1 — receitas, benefícios e despesas rastreáveis

- [ ] Modelar fontes de receita (ex.: salário e Bolsa Família) sem fixar o valor oficial; registrar cada recebimento com data/valor editável e mostrar totais por mês/origem.
- [ ] Adicionar saldo/conta de benefício para o cartão cesta básica CDL (valor configurável, R$ 100 como exemplo); registrar cargas, despesas e saldo restante, sem parcela/fatura de crédito.
- [x] Lançar receita/despesa manual com descrição, categoria, data, valor, conta e nota; o editor de transações já cobre esses campos.
- [ ] Estender o lançamento para salvar também a origem do dinheiro e anexos/comprovantes, sem duplicar o fluxo manual existente.
- [ ] Ligar despesas a uma ou mais origens de recursos para relatório “para onde foi”; impor que alocações mistas somem exatamente a despesa.
- [ ] Confirmar se basta identificar transferência já existente como PIX ou se é preciso um campo “meio de pagamento”; preservar origem, destino, nota e regra de que transferência não é renda/despesa.
- [ ] Definir tratamento de despesa sem origem e de conta com saldo misturado; não inferir origem pelo nome da conta.

### P1 — recibo por foto ou texto

- [ ] Aceitar digitação/colagem do texto de um recibo e anexar foto opcional local à despesa.
- [ ] Avaliar OCR local no dispositivo como sugestão de estabelecimento, data, total e itens; sempre exigir revisão/confirmar antes de gravar.
- [ ] Testar parser de texto, fixtures de OCR, edição de campos, valores em centavos, duplicidade, imagem ausente e falha de leitura.
- [ ] Validar câmera/galeria e OCR real em aparelho; decidir sobre backend OCR só após medir a qualidade local e documentar privacidade/custo.

### P1 — demonstração que prove o produto

- [x] Substituir o fluxo destrutivo por um banco demo separado; testes confirmam que alternar para demo e voltar preserva o perfil financeiro.
- [ ] Carregar um demo completo e claramente fictício com fontes de receita, saldo CDL, despesas atribuídas, transferências com nota, dois cartões, metas, orçamento e recorrentes.
- [ ] Mostrar gráficos populados em Início e Relatórios, além dos saldos e lançamentos nas abas pertinentes.
- [x] Preservar isolamento: carregar e sair do demo não modifica os dados reais; teste de providers confirma a separação.
- [ ] Expandir widget tests para Início, Transações, Contas, Cartões, Relatórios e Configurações no demo, confirmando gráficos/valores visíveis em cada tela.
- [ ] Adicionar testes de coerência: soma por origem, saldo de benefício, transferência que zera/realoca entre contas e reset idempotente.
- [x] Mostrar entrada do demo em Ajustes e botão em telas vazias, sem integração ou credenciais; o perfil demo é isolado do perfil real e a sincronização em nuvem fica indisponível durante o demo.

## O que já funciona (inventário de código/testes; confirmar visualmente ao iniciar)

- Contas, categorias, subcategorias, receitas, despesas e transferências.
- Lançamento manual de receita/despesa com valor, categoria, data, conta, descrição e nota; transferência entre contas com nota genérica.
- Panorama/dashboard, transações com filtros, orçamentos e metas.
- Recorrências, relatórios/PDF e exportação CSV/PDF.
- Cartões de crédito, compras parceladas e parcelas/faturas.
- Categorias iniciais, tema claro/escuro, PIN, lixeira/restauração.
- Modo de demonstração com dados fictícios em banco local separado, sem integração externa; o carregamento já foi visto no Edge e testado em telas principais.
- Autenticação/sincronização Supabase quando compiladas credenciais; app local continua sem backend configurado.

### O que o demo já prepara/testa

- `DemoData.load` prepara cerca de 2 anos de movimentações e dados para contas, gráficos, orçamento, metas, recorrências, compras e categorias.
- Testes existentes verificam séries semanais/mensais/anuais com receitas e despesas, idempotência, saldos positivos e presença de 2 cartões de crédito + compras parceladas.
- Um teste de widgets percorre dashboard, transações, orçamentos, metas, recorrências, cartões e categorias personalizadas.
- Dados demo são independentes de contas conectadas: são exemplos locais fictícios. O carregamento, os gráficos no painel, cartões e a saída para o perfil principal foram vistos no Edge; smoke tests percorrem painel, transações, orçamentos, metas, recorrentes, cartões e categorias. Ainda faltam testes de tela para Relatórios/Contas/Ajustes, benefícios CDL/Bolsa Família, rastreio de origem e recibos. A demonstração contém transferências genéricas, ainda sem identificação/nota PIX consistente. Portanto, a demonstração básica funciona, mas “demo mostra tudo” segue em aberto.

### Decisão provisória de backend

- Manter um app Flutter e SQLite local; o mesmo código pode ser compilado para Android.
- Não criar backend Node/Vercel nem servidor no PC neste primeiro marco: o Supabase opcional já está no código. Reavaliar se surgirem API para outros clientes, OCR remoto ou sync multi-dispositivo que o Supabase existente não atenda.

O inventário acima vem de código e testes existentes. Não é confirmação de que cada fluxo foi validado em dispositivo ou navegador nesta sessão.

## Sincronização local-first (implementação em revisão)

- [x] Adicionar motor incremental com transporte isolado, controle de estado e avisos Realtime; o app local continua disponível sem configuração Supabase.
- [x] Versionar schema/RLS para sincronizar linhas por usuário autenticado e manter anexos de recibo locais.
- [x] Cobrir retry/idempotência, conflito de timestamp, exclusões e configuração ausente com testes focados.
- [ ] Executar migração contra projeto Supabase real e validar isolamento entre duas contas, sessões expiradas e reconexão; essa integração remota permanece não verificada.
- [ ] Revalidar análise estática e build web em ambiente com Flutter disponível. Nesta sessão lutter analyze --no-pub não iniciou porque lutter não está no PATH do checkout de publicação.

Verificação de código anterior nesta sessão: lutter test --no-pub — 171 testes passaram; os testes focados de startup, providers, telas e sync passaram (28).
