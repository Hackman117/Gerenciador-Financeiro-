# Tarefas do FinaMind

Lista viva para continuarmos por etapas. `[x]` significa concluído com a evidência descrita; `[ ]` significa aberto. Não marcar tarefa concluída só porque o build compilou.

## Situação observada

- **App / primeira abertura:** o debug do Flutter no Edge falhou ao conectar o cliente de depuração por WebSocket, deixando recursos Dart em `ERR_CONNECTION_REFUSED`. O build web release servido em `http://localhost:8766` abriu o FinaMind; o painel foi visto e a demonstração foi carregada e encerrada visualmente.
- **Sessão de validação web:** a porta antiga `127.0.0.1:8767` segue sem resposta HTTP confiável e não foi alterada. Em Edge isolado, o build release em `127.0.0.1:8766` abriu e mostrou Panorama, Cartões e Transações. Quatro GETs concorrentes deram 200: `/` (1.599 bytes), `/main.dart.js` (5.671.843), `/sqlite3.wasm` (748.686) e `/drift_worker.js` (373.629). Um BrowserContext novo, sem armazenamento web, carregou o Panorama vazio com entrada para o demo; a inspeção de console/exception não registrou erros. O demo carregado reapareceu após recarga no perfil persistente. Procedimento e limites estão em [`docs/testing/validacao-web-local-2026-12-20.md`](docs/testing/validacao-web-local-2026-12-20.md); o fluxo debug continua não validado.
- **Rechecagem do listener Dart:** em 20/12/2026, `8767` continuava associado ao PID `20876`, com processo pai Dart `5696`; ambos foram preservados. O script `E:\dev\serve_finamind_8767.dart` implementa respostas HTTP simples, mas GETs para `/`, `/missing` e `/index.html` expiraram após quatro segundos; uma leitura HTTP direta por TCP em `/not-here` também expirou em dois segundos. Isso confirma ausência de resposta até para recurso inexistente, mas ainda não identifica a causa interna do listener. Não encerrar ou substituir os processos sem pedido explícito.
- **Tentativa debug isolada:** em `8770` livre, `flutter run -d edge` chegou a “Waiting for connection from debug service on Edge” e então falhou ao remover `build/flutter_assets` por falta de acesso. Nenhum listener permaneceu na porta. O comando atualizou temporariamente registrantes de plugins; os sete arquivos foram restaurados, `pubspec.lock` permaneceu sem diff e o checkout voltou a ficar limpo antes desta nota. O problema do debug segue aberto.
- **Inicialização:** `main()` agora mostra uma tela de progresso antes de aguardar locale e banco. Após 30 segundos ou erro, oferece mensagem e nova tentativa. Isso evita uma página branca silenciosa, mas o defeito específico do servidor de debug/WebSocket continua sendo investigado. O Drift web ainda usa `sqlite3.wasm`/`drift_worker.js`.
- **Testes:** em 20/12/2026, suíte completa passou com **217 testes, 0 falhas** em 2min48s. `flutter analyze --no-pub --no-fatal-infos` não encontrou erros de compilação e listou 61 informações/depreciações. O harness ainda avisa sobre múltiplas instâncias Drift em testes. Cobertura estrutural anterior é 52,54% e não mede cobertura das regras. Flutter 3.50.3 / Dart 3.14.3 disponível em `E:\dev\flutter`.
- **Código:** `lib/data/database.dart` concentra schema e operações de muitas áreas; cartões/compras/parcelas agora estão declarados como tabelas Drift na versão 9, preservando as tabelas SQL e datas em milissegundos. As queries ainda usam SQL bruto e podem ser migradas gradualmente.
- **Compras e metas:** schema Drift v9. A lista `shopping_list_items` (v7) funciona offline com quantidade, marcação e exclusão lógica; metas `savings` e `purchase` (v8) têm alvo, prazo, aportes e progresso. O demo inclui metas de compra concluída e em andamento. Para sincronização, aplique as migrações `202612210001_shopping_list_items.sql` e `202612210002_purchase_goals.sql` no Supabase.
- **Docs:** a estrutura para regras, arquitetura, testes, inventário, README e tarefas foi criada/adaptada dos projetos vizinhos. O README já aponta os assets WASM/worker presentes em `web/` e não os descreve como ausentes.
- **Marca/UI:** paleta atual é verde `#0E9F6E` com temas claro/escuro. Marca FinaMind aparece no shell de desktop/mobile e no favicon/ícone PWA SVG. O Android agora tem VectorDrawable para API 21+ e ícone adaptativo para API 26+, com camada monocromática disponível para Android 13+ (API 33); os XMLs passaram por parse estático, mas faltam build e inspeção no emulador. Os 15 PNGs iOS agora seguem o catálogo, têm dimensões verificadas e RGB sem canal alfa; compilação iOS não foi feita nesta máquina Windows. Capturas reais do painel, cartões e transações estão em `docs/screenshots/`.
- **Segurança do demo:** a demonstração agora usa o banco separado `finamind_demo`; alternar entre demo e perfil real não apaga nem sobrescreve os dados reais. Os exemplos não exigem contas integradas, credenciais ou conexão externa. O demo fica persistido localmente para abrir novamente.
- **Reabertura do demo:** a escolha do perfil agora é gravada no banco primário. No bootstrap, o app restaura demo somente quando ele estava selecionado e o seed está válido; sair grava perfil real, mantendo exemplos guardados sem reativá-los.
- **Acesso ao demo:** no perfil vazio, o Panorama agora mostra “Veja o FinaMind em ação” e o botão de carregar demo antes dos gráficos. O botão antigo ao fim da lista permanece como atalho.
- **Recuperação do dashboard:** a consulta agora tem limite de 20 segundos, mostra mensagem pt-BR e botão “Tentar novamente” em caso de falha/tempo excedido. Teste de widget confirma erro → nova tentativa → painel. Ainda falta identificar e corrigir a causa de qualquer timeout real.
- **Transferências:** o código aceita transferência entre contas, origem/destino, valor, data, descrição e notas. O demo as descreve como Pix fictício entre contas próprias. Ainda não há integração bancária Pix.

## Próxima sequência

### P0 — abrir e ver o app

- [x] Compilar o build web release; recompilado em 20/12/2026 após a restauração do perfil demo.
- [x] Confirmar que o servidor local serviu a aplicação e que o Edge mostrou o shell/painel pelo menos uma vez.
- [x] Reproduzir a espera transitória ao atualizar o Edge: o próximo quadro mostrou o painel; travamento persistente ainda não reproduzido.
- [x] Abrir BrowserContext limpo e guardar a captura do estado vazio; após até 35 s o Panorama e o CTA do demo estavam visíveis, com localStorage vazio e zero erros/exceções JS capturados. A tela está em `docs/screenshots/first-run-demo-entry.png`.
- [x] Repetir teste de recarga/persistência do demo no Edge isolado; após recarregar o build release em `127.0.0.1:8766`, o Panorama reapareceu com o mesmo perfil demo e valores. Ainda falta provar em sessão limpa.
- [x] Comparar o servidor Dart antigo com uma implementação local concorrente: quatro GETs simultâneos em `127.0.0.1:8766` retornaram HTTP 200 para HTML, `main.dart.js`, SQLite WASM e worker; o Dart em `127.0.0.1:8767` não enviou bytes em quatro segundos. A evidência separa o build release e seus assets do servidor antigo, cuja causa interna ainda não foi determinada.
- [ ] Instrumentar e diagnosticar `dashboardProvider` (queries agregadas e `.first` das streams) e conexão Drift/WASM; identificar por que o cliente debug falha via WebSocket no Edge.
- [x] Garantir um primeiro quadro visível durante inicialização, com loading, erro recuperável e timeout; testes de widget cobrem progresso, falha, nova tentativa e timeout.
- [ ] Fazer abertura estável em duas sessões/recargas no Edge usando o fluxo debug e comparar com o build release.
- [x] Expor erro recuperável em pt-BR no dashboard, limite de 20 s e teste de regressão com nova tentativa.
- [ ] Validar Android com SQLite nativo no emulador/aparelho para comparar o comportamento com Web/WASM. Emulador `emulator-5554` está ativo.
- [ ] Build Android inicial identificou AGP 9.1.0 abaixo do mínimo do Flutter 3.50 (9.1.1). Gradle/AGP/KGP foram atualizados para os valores padrão recomendados do Flutter 3.50; depois disso a instalação do NDK foi bloqueada pelos termos do Android SDK CLI. O SDK está em `D:\AndroidEmu\sdk` e JDK 17 portable em `E:\dev\java17`; aguarda-se confirmação para aceitar a licença e seguir sem métricas.

### P1 — qualidade e arquitetura

- [x] Validar alterações: suíte completa após novos casos de migração v1/v2 e Supabase ausente — 217 testes passaram, 0 falhas após integrar a marca no shell; análise não encontrou erros e listou 61 informações/depreciações. Cobertura estrutural anterior é 52,54%.
- [x] Rodar `flutter test --coverage` e documentar a linha de base real; em 20/12/2026, 200 testes passaram e o LCOV registrou 6.170 de 11.744 linhas executáveis (52,54%). Essa medida é estrutural, não prova cobertura de regras de negócio; ver `docs/testing/regra-obrigatoria-de-testes.md`.
- [x] Testar migrações de bancos v1/v2; testes percorrem v1→v9 e v2→v9 e preservam um lançamento de 4.321 centavos, descrição e colunas adicionadas.
- [x] Declarar cartões, compras e parcelas como tabelas Drift na v9; teste v8→v9 confirma preservação de valores e timestamps em milissegundos. A troca das queries SQL por consultas/companions Drift segue pendente.
- [ ] Extrair schema/DAOs por domínio gradualmente, iniciando pelo domínio de transações; preservar API, centavos e transações atômicas.
- [x] Cobrir localmente Supabase sem credenciais, falha de push/pull, retry, mudança/expiração de sessão, isolamento local por usuário, concorrência de `updated_at` e reconciliação de categorias/contas. Casos testados em `test/sync_engine_test.dart`.
- [ ] Validar sincronização remota real com duas contas, reconexão, exclusões/restauração e sessão expirada em um projeto Supabase de teste.
- [ ] Criar smoke real de Web/WASM e Android; marcar plataforma/plugin não testado como “não medido”.
- [x] Validar CI hospedado com análise, suíte completa e build web; primeira execução `2aec909` passou em 3min19s, e a execução `a3998a7` passou em 2min47s. A segunda execução validou também as versões Android atualizadas. O run `a74695e` foi cancelado por concorrência quando o commit seguinte iniciou.
- [x] Marca/favicon publicados no commit `9827c66`; o CI correspondente passou (run [50646778428](https://github.com/Hackman117/Gerenciador-Financeiro-/actions/runs/50646778428), `verify` concluído com sucesso em 20/12/2026).

### P2 — apresentação do produto

- [x] Tirar capturas reais sem dados pessoais da primeira abertura, painel com gráficos, transações e cartões no build web release; revisar visualmente os quatro arquivos em `docs/screenshots/`. Contas e recibos ainda não têm captura dedicada.
- [x] Criar GIF de navegação com três telas reais, revisar o resultado e inserir no README; o arquivo `docs/screenshots/demo-tour.gif` tem 720×500 px, três quadros e 52 KB. Gerado em ferramenta temporária fora da stack do app após revisão de licença, código e dependências (avaliação em `docs/pesquisa-open-source.md`).
- [x] Integrar a marca no shell desktop/mobile e atualizar favicon/manifest PWA com a marca SVG; testes de widget cobrem shell desktop e drawer móvel. Comparação open source em `docs/pesquisa-open-source.md` justifica não adicionar `flutter_svg` para desenhar um único símbolo simples.
- [x] Criar os recursos nativos de launcher Android com VectorDrawable, adaptive icon e variante monocromática, mantendo a mesma marca vetorial sem pacote. XML bem-formado foi verificado; build e teste visual no emulador estão pendentes pelo bloqueio NDK.
- [x] Gerar os 15 PNGs do catálogo iOS a partir do símbolo FinaMind; validar dimensões de cada entrada `Contents.json`, canal RGB sem alfa e revisar visualmente o ícone de 20 px e o de 1024 px. A compilação Xcode permanece não medida porque este ambiente é Windows.
- [ ] Rever cores, tipografia, gráficos, estados vazios e o widget/componente apontado pelo usuário em Edge e Android; definir exatamente qual widget na revisão visual.
- [x] Atualizar README com funcionalidades implementadas, setup, plataformas verificadas, testes conhecidos, limites, links aos documentos, quatro capturas reais e GIF animado revisado.
- [x] Criar primeira logo SVG e integrar no README, favicon e manifest web.
- [x] Documentar a avaliação inicial: manter Flutter local-first; não criar Node/Vercel ou servidor no PC sem requisito comprovado.

### P1 — receitas, benefícios e despesas rastreáveis

- [x] Modelar fontes de receita (ex.: salário e Bolsa Família) sem fixar valor oficial; cada recebimento mantém data/valor editável e os relatórios consolidam mês/período por fonte.
- [x] Adicionar tipo de conta de benefício (saldo configurável; R$ 100 continua só exemplo), com cargas e compras registradas como receitas/despesas da conta e saldo reativo; não cria limite/fatura de crédito. Teste de widget valida conta CDL, carga de 10000 centavos, gasto de 1250, saldo de 8750 e ausência de cartão de crédito vinculado.
- [x] Lançar receita/despesa manual com descrição, categoria, data, valor, conta e nota; o editor de transações já cobre esses campos.
- [x] Estender o lançamento para salvar a origem do dinheiro no mesmo fluxo de despesa: uma ou mais receitas, parcela em centavos, soma exata e disponibilidade; origem segue opcional para saldo misturado.
- [x] Ligar despesas a zero ou mais recebimentos registrados; se houver origem, impor soma exata em centavos, disponibilidade e atomicidade. Testes cobrem duas fontes, edição, exclusão/restauração e valores sem origem.
- [x] Mostrar no relatório e PDF gastos atribuídos por recebimento e total sem origem; a conta pagadora não é usada para inferir a origem.
- [x] Criar entidade nomeada de fonte de renda, associar vários recebimentos e consolidar recebidos/gastos atribuídos por fonte no relatório e PDF. Migração Drift v4→v5; teste focado incluído. Migração Supabase versionada, ainda não aplicada em projeto real.
- [x] Confirmar a semântica de PIX: para transferência manual entre contas próprias, descrição/nota identificam “Pix” sem campo ou integração bancária adicional; preservar origem, destino e exclusão de renda/despesa. Testes de saldo e de realocação total/parcial cobrem a regra; decisão e referência open source estão em `docs/pesquisa-open-source.md`.
- [x] Definir despesa sem origem como “não atribuída” e não inferir pela conta pagadora; o relatório mostra esse total separado. Vínculos são manuais e nunca presumem a origem de saldo misturado.

### P1 — recibo por foto ou texto

- [x] Definir contrato textual: texto colado/manual sugere comércio, data e total revisáveis, funciona no web sem OCR nativo e só é salvo nas observações com escolha explícita.
- [x] Definir contrato de OCR como texto preliminar que preenche comércio, data e total revisáveis; só a ação explícita de salvar registra a despesa.
- [x] Revisar opções OCR open source e registrar a adoção restrita ao Android: `tesseract_ocr` 0.6.0 (BSD-3-Clause) e modelo português `por.traineddata` (Apache-2.0); ver `docs/pesquisa-open-source.md` e avisos em `docs/licenses/`.
- [x] Aceitar texto colado/digitado no editor de despesa e sugerir comércio/data/valor editáveis; texto bruto só vai às observações se a pessoa marcar a opção e recebe aviso sobre sync.
- [x] Anexar foto opcional local à despesa sem sincronizá-la por padrão; uma imagem até 8 MB é salva no SQLite junto da transação, exibida ao editar e pode ser removida. Testes cobrem gravação/substituição/remoção, validação e editor; seleção real de câmera/galeria ainda requer aparelho.
- [x] Marcar na lista quais lançamentos têm recibo, com tooltip acessível; a stream observa só os IDs dos anexos, o teste de widget verifica inclusão/remoção e outro teste verifica erro visível em pt-BR. Os 3 testes focados passaram; a suíte completa anterior passou com 224 testes e o CI executará a suíte com o caso novo.
- [x] Integrar OCR local no Android como sugestão de estabelecimento, data e total; exige revisão e ação explícita para gravar. Extração de itens ainda não está implementada.
- [x] Cobrir serviço OCR com bytes locais, limpeza de arquivo temporário em sucesso/falha, plataforma disponível e imagem vazia; widget confirma sugestões sem gravar a transação. Ainda faltam fixtures de reconhecimento real, duplicidade e recuperação da seleção após encerramento da atividade Android.
- [ ] Validar câmera/galeria e OCR real em aparelho; decidir sobre backend OCR só após medir a qualidade local e documentar privacidade/custo.

### P1 — demonstração que prove o produto

- [x] Substituir o fluxo destrutivo por um banco demo separado; testes confirmam que alternar para demo e voltar preserva o perfil financeiro.
- [x] Carregar um demo fictício com Bolsa Família como categoria de renda, carga mensal fictícia CDL de exemplo (R$ 100), compras debitadas da conta CDL, Pix anotado, dois cartões ativos e um arquivado, metas, orçamento e recorrentes. Testes confirmam ledger/saldo positivo e não zerado do benefício.
- [x] Confirmar por teste de widget e navegador que Início e Relatórios mostram os totais do mês atual; no build correto, ambos exibem R$ 6.200,00 de receita e R$ 4.385,27 de gastos. Contas e Transações também foram conferidas no demo.
- [x] Preservar isolamento: carregar e sair do demo não modifica os dados reais; teste de providers confirma a separação.
- [x] Persistir a escolha `demo`/`real` e restaurar o perfil ativo no bootstrap; `test/providers_test.dart` cobre seleção ausente, demo selecionado e saída explícita. Pesquisa sobre persistência Riverpod registrada em `docs/pesquisa-open-source.md`; sem nova dependência.
- [x] Exibir o CTA do demo na primeira dobra do Panorama vazio; teste de widget falhou antes da UI e passou depois da implementação. A escolha e o isolamento do perfil são cobertos no teste de providers.
- [x] Expandir widget test para Início, Transações, Contas, Cartões, Relatórios e Configurações no demo, confirmando dados visíveis e ausência de exceção de render.
- [x] Testar soma por origem e parcela não atribuída na demonstração; saldo remanescente CDL e carga idempotente também têm verificações.
- [x] Testar transferência entre contas com saldo zerado e realocado: transferência integral para carteira zera a origem; realocação parcial para poupança preserva saldo agregado e não vira receita/despesa. Teste focado passou; referência open source registrada em `docs/pesquisa-open-source.md`.
- [x] Mostrar entrada do demo em Ajustes e botão em telas vazias, sem integração ou credenciais; o perfil demo é isolado do perfil real e a sincronização em nuvem fica indisponível durante o demo.

## O que já funciona (inventário de código/testes; confirmar visualmente ao iniciar)

### Lista de compras

- [x] Adicionar, marcar/desmarcar e remover itens com quantidade livre; dados persistem offline no SQLite e migram de schema v6 para v7; metas de compra com tipo `purchase` estão no schema v8, schema local atual v9.
- [x] Mostrar carregamento e falha de leitura explicitamente; erros ao adicionar, marcar e remover mostram mensagem em português.
- [x] Integrar à navegação por rail/drawer e à sync opcional; teste cobre fluxo de UI, persistência e validações.
- [ ] Validar sync em projeto Supabase com duas contas depois de aplicar a migração; depende de projeto/credenciais de teste configurados.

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
- Dados demo são independentes de contas conectadas e ficam locais. `DemoData.load` inclui recebimentos fictícios de Bolsa Família, CDL, salário e freelance agrupados em fontes nomeadas, alocações explícitas nas despesas, saldo CDL remanescente, dois cartões ativos + um arquivado, transferências descritas como Pix e registros para relatórios. Testes verificam totais por fonte, atribuídos e sem origem. O CTA e a carga a partir de perfil vazio passaram no widget test focado, e a primeira abertura foi vista em BrowserContext Web limpo. O seed também anexa um cupom demonstrativo sem valor fiscal; teste dedicado verifica bytes e MIME. A validação Supabase real continua pendente.

### Decisão provisória de backend

- Manter um app Flutter e SQLite local; o mesmo código pode ser compilado para Android.
- Não criar backend Node/Vercel nem servidor no PC neste primeiro marco: o Supabase opcional já está no código. Reavaliar se surgirem API para outros clientes, OCR remoto ou sync multi-dispositivo que o Supabase existente não atenda.

O inventário acima vem de código e testes existentes. Não é confirmação de que cada fluxo foi validado em dispositivo ou navegador nesta sessão.

## Sincronização local-first (implementação em revisão)

- [x] Adicionar motor incremental com transporte isolado, controle de estado e avisos Realtime; o app local continua disponível sem configuração Supabase.
- [x] Versionar schema/RLS para sincronizar linhas por usuário autenticado e manter anexos de recibo locais.
- [x] Cobrir retry/idempotência, conflito de timestamp, exclusões e configuração ausente com testes focados.
- [ ] Executar migração contra projeto Supabase real e validar isolamento entre duas contas, sessões expiradas e reconexão; essa integração remota permanece não verificada.
- [x] Verificar manualmente o build release Web/WASM em Edge limpo e após recarga; o Panorama e o CTA do demo apareceram sem erros JS. Evidência e limites em `docs/testing/validacao-web-local-2026-12-20.md`.
- [ ] Validar Android com SQLite nativo em aparelho/emulador e acrescentar smoke automatizado Web/WASM + Android; o teste manual Web release não cobre debug nem todos os plugins.

Verificação anterior em 20/12/2026: `flutter test --no-pub --reporter compact` — **206 testes passaram, 0 falhas**. `flutter analyze --no-pub` encontrou **58 informações/depreciações e nenhum erro de compilação** (retorno 1 por informações). O build web release após a introdução do picker compilou; a seleção em navegador/aparelho ainda requer confirmação real.

## Próxima validação local (20/12/2026)

- [x] Adicionar lista de compras offline; persistência, validação, marcação e migração v3→v9 cobertas por `test/shopping_list_test.dart` e `test/database_test.dart`.
- [x] Criar migração remota da lista com RLS por usuário; não aplicada a projeto real.
- [x] Revisar a suíte completa após as mudanças: `flutter test --no-pub --reporter compact` passou com **217 testes e 0 falhas** em 20/12/2026; análise terminou sem erros, com 61 informações/depreciações.
- [x] Compilar o build web release atualizado com `--output E:\temp\finamind-web-v8-build`; concluído em 441,6 s. O runtime em sessão limpa/recarga ainda precisa de inspeção no navegador.
- [x] Recompilar web release após integrar o símbolo no shell e trocar favicon/ícone PWA por `finamind.svg`; `E:\temp\finamind-web-brand-check` foi criado em 346,9 s, e o HTML/manifest compilados apontaram para o SVG. Runtime em navegador limpo ainda precisa de validação.
- [x] Criar meta tipada de compra com alvo, prazo/aportes e progresso; migração aditiva v7→v8 preserva metas existentes como `savings` e testes cobrem persistência e criação pela UI.
- [ ] Confirmar câmera/galeria e recuperação do picker num Android físico/emulador; ausência de alvo local deve ficar registrada como bloqueio ambiental.
- [ ] Aplicar as migrações de alocação, fontes e lista a projeto Supabase de teste e executar isolamento entre usuários, reconexão e sessões expiradas.
- [x] Declarar cartões/compras/parcelas como tabelas Drift tipadas na versão 9, preservando timestamps. [ ] Migrar gradualmente as queries para Drift e ampliar validação de bancos históricos.
- [ ] Validar OCR nativo implementado com evidência de licença/manutenção/segurança em aparelho; o serviço e a sugestão revisável já têm testes locais, falta medir reconhecimento real.
- [x] Anexar ao README capturas reais do Panorama, Cartões e Transações e GIF animado, feitos no build Web release; a recarga do perfil demo persistiu no Edge isolado. A primeira abertura em sessão limpa também foi vista; o fluxo debug e plataformas nativas continuam sem validação completa.
- [x] Validar o seed do recibo demo em CI: o run [50669893761](https://github.com/Hackman117/Gerenciador-Financeiro-/actions/runs/50669893761), no commit `a2f98c2`, passou análise, 223 testes e build web release. No Windows, o build padrão ainda falhou ao acessar `build/web/assets`; essa falha local não ocorreu no runner hospedado.
- [x] Corrigir o teste de providers que carregava o asset demo sem inicializar o binding Flutter. Os dois casos falhavam no CI por `ServicesBinding` ausente; após a correção, a suíte completa passou localmente e no CI.
- [x] Validar no CI a alteração mais recente do indicador de recibo na lista de transações: o run [50673833092](https://github.com/Hackman117/Gerenciador-Financeiro-/actions/runs/50673833092), no commit `f9fa256`, passou setup, dependências, análise, suíte completa e build Web release.

### Validação OCR local (20/12/2026)

- [x] OCR Android implementado com Tesseract e modelo português empacotado; fotos são processadas em arquivo temporário local, removido em sucesso ou erro. Web/desktop preservam o caminho manual.
- [x] `flutter test --no-pub --reporter compact test/receipt_ocr_test.dart`: **4 testes passaram**. O teste de widget `OCR da foto sugere campos e exige revisão antes de salvar` também passou isoladamente, confirmou sugestões editáveis e que nenhuma transação é gravada automaticamente.
- [x] `flutter build web --release --no-pub --output E:\temp\finamind-ocr-web-build`: concluído em **511,4 s**, inclusive dry run WASM. Não valida o runtime em navegador.
- [x] `flutter analyze --no-pub`: sem erros de compilação; **61 informações/depreciações** mantidas, incluindo avisos preexistentes do Flutter 3.50.3. O comando retorna código 1 por itens informativos.
- [x] CI pós-integração ([run 50654879947](https://github.com/Hackman117/Gerenciador-Financeiro-/actions/runs/50654879947)) passou análise, suíte completa e build Web. Localmente, o conjunto completo foi interrompido após o primeiro caso do `AppShell` exceder o timeout de 120 s; os testes OCR focados passaram.
- [ ] Medir OCR com recibos de exemplo em aparelho Android, confirmar qualidade de comércio/data/total, atividade encerrada e seleção real de câmera/galeria. O build Android continua sujeito ao aceite local dos termos do NDK.
