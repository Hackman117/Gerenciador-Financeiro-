# Estratégia de testes do FinaMind

Esta regra adapta o ciclo Red/Green e a prestação de contas dos projetos vizinhos à stack Flutter. A linha de base estrutural foi medida em 20/12/2026; não herdar números de outros repositórios.

## Para cada correção ou comportamento novo

1. Escrever um critério observável e identificar camada, casos de erro, vazio e limite.
2. Criar teste que reproduza a falha/requisito e executar para observar Red quando viável.
3. Implementar a alteração mínima e confirmar Green.
4. Rodar `flutter analyze` e o conjunto focado; rodar `flutter test` completo quando a mudança cruza camadas.
5. Registrar comandos e resultados reais em `TAREFAS.md` ou neste documento.

Não enfraquecer asserções, ignorar testes, reduzir thresholds para ficar verde ou declarar cobertura baseada só em arquivos de teste existentes.

## Camadas e evidência esperada

| Camada | Evidência mínima |
|---|---|
| Regras puras: moeda, datas, cálculos e recorrência | entradas nominais, bordas, inválidas e resultados exatos |
| Drift/SQLite | constraints, migrações, atomicidade, exclusões, restauração e consultas agregadas |
| Providers/controllers | sucesso, loading, erro, invalidação e alteração visível do estado |
| Widgets/rotas | interação por texto/semântica, navegação e mudança de conteúdo |
| Bootstrap | abertura do app, inicialização do banco e mensagem visível quando inicialização falha |
| Web/WASM | inicialização SQLite no navegador, assets WASM/worker e persistência após recarregar |
| Supabase/sync | configuração ausente, sessão, rede/servidor indisponível, conflitos e exclusões |
| Exportação/relatórios | arquivo/bytes válidos, casos vazios e erros de plataforma |

`flutter test` não comprova que navegador, plugins nativos, armazenamento web ou assinatura de release funcionam. Essas integrações precisam de smoke por plataforma; o que não for executado permanece “não medido”.

## Linha de base

- Inventário estático atualizado em 20/12/2026: 24 arquivos `*_test.dart`; a suíte completa mais recente passou com 232 casos, sem falhas nem avisos Drift.

### Primeira extração de DAO

Em 20/12/2026, `TransactionsDao` recebeu a leitura reativa e o upsert básico
dos lançamentos, mantendo os métodos de fachada do `AppDatabase`. O teste
adicionado valida chamada direta do DAO e compatibilidade pela fachada.
`flutter test --no-pub --reporter compact test/transactions_test.dart` passou
com **25 testes e 0 falhas**. Depois da geração Drift e da extração,
`flutter test --no-pub --reporter compact` passou com **232 testes e 0 falhas**
em 1 minuto e 58 segundos. `flutter analyze --no-pub --no-fatal-infos` terminou
sem erros e listou **61 informações/depreciações**. A cobertura não foi medida
novamente nesta etapa.

### Execução completa posterior

Em 20/12/2026, após agregar `totalBalance()` em uma consulta Drift, a execução
`flutter test --no-pub --reporter compact` passou com **230 testes e 0 falhas**
em 4 minutos e 23 segundos. Isso inclui o novo teste que instrumenta o executor
e exige uma única consulta SELECT para quatro contas. A suíte emitiu avisos
conhecidos de múltiplas instâncias `AppDatabase`; eles não foram silenciados.
`flutter analyze --no-pub --no-fatal-infos` concluiu sem erros de compilação e
listou **61 informações/depreciações**. A cobertura não foi medida nesta rodada.

### Correção da identidade do banco demo

Em 20/12/2026, a primeira execução completa após separar `DemoDatabase`
passou com **231 casos e 0 falhas**, mas revelou avisos de Drift em dois testes
que abriam bancos instrumentados/legados ao lado do banco padrão, com
executores diferentes. Fixtures explícitas por subtipo foram usadas em
`database_test.dart` e `transactions_test.dart`; os conjuntos focados passaram
com 18 e 24 casos, respectivamente. A segunda execução completa passou com
**231 casos e 0 falhas**, sem avisos de múltiplas instâncias Drift.
`flutter analyze --no-pub --no-fatal-infos` também concluiu sem erros e listou
**61 informações**. Cobertura não foi medida nesta rodada.

Em 20/12/2026, `flutter test --no-pub --reporter compact` concluiu com **217
testes e 0 falhas**. A execução levou 2 minutos e 48 segundos. Incluiu os testes
de migração v1/v2 até v9 e sincronização sem credenciais Supabase. Drift
emitiu avisos de múltiplas instâncias `AppDatabase` em testes; apesar do aviso,
a suíte terminou com sucesso. Tratar esses avisos como dívida do harness e
verificar isolamento/concorrência antes de silenciá-los. Esta execução não
atualiza a linha de base de cobertura, que exige `flutter test --coverage`.
- `flutter analyze --no-pub --no-fatal-infos` terminou sem erros com 61 informações/depreciações.
- Os testes cobrem contas, transações, orçamento/metas/recorrência, cartões, autenticação, banco, dados demo, relatórios, dinheiro, botões e smoke de telas.
- Execução registrada em 19/12/2026: `flutter test --no-pub` — **155 testes passaram, 0 falhas**. `flutter analyze --no-pub` concluiu com **50 informações/avisos de depreciação** e nenhum erro de análise (retorno 1 por itens informativos).
- Flutter/Dart neste ambiente: Flutter **3.50.3 stable**, Dart **3.14.3**. O projeto declara `sdk: ^3.13.5`.
- Cobertura percentual/por linha/branches: **não medida**; `flutter test` não produz por si só relatório de cobertura.
- Próximo gate: `flutter test --coverage`, registrar o relatório e iniciar smoke real de Web/WASM e Android. Resolver falhas sem definir percentual obrigatório antes da linha de base.

## Pesquisa de soluções open source

Antes de implementar comportamento novo ou adicionar dependência, registre em docs/pesquisa-open-source.md o problema, alternativas examinadas, licença, atividade, segurança, testes, compatibilidade e decisão. Quando uma implementação externa inspirar um caso de teste, transforme o cenário em teste do domínio FinaMind; não trate os testes publicados pelo projeto externo como evidência de que nosso código funciona.

## Execução posterior

Em 20/12/2026, `flutter test --no-pub --reporter expanded` passou com **173 testes e 0 falhas**, incluindo seed CDL/Bolsa Família, teste de widgets das telas do demo e regressão dos Relatórios após trocar o banco ativo. `flutter analyze --no-pub` examinou o projeto e listou **55 informações/depreciações**, sem erro de compilação; o código de saída é 1 por esses itens. Cobertura percentual e validação em aparelho continuam não medidas; o build web release abriu em navegador nesta sessão, mas o fluxo debug/Edge e recarga limpa seguem pendentes.

Na implementação de alocação de despesas por recebimento, em 20/12/2026,
`flutter test --no-pub --reporter expanded test/funding_allocations_test.dart
test/database_test.dart test/sync_engine_test.dart test/demo_data_test.dart
test/report_test.dart test/buttons_test.dart test/screens_smoke_test.dart` passou
com **85 testes, 0 falhas**. O teste de migração v3→v4 mostrou o aviso do Drift
sobre mais de uma instância de `AppDatabase` no executor de teste em memória;
o caso concluiu e preservou a transação. `flutter analyze --no-pub` concluiu com
**55 informações/depreciações**, sem erro de compilação; retornou código 1 por
esses itens informativos. Cobertura permanece não medida. A migração remota foi
versionada, mas não aplicada a um projeto Supabase.

Na etapa seguinte, em 20/12/2026, foram adicionados `income_sources`, o vínculo
opcional `transactions.income_source_id` e o resumo por fonte. A migração local
v3→v5 preserva os registros; a migração Supabase está versionada e ainda não foi
aplicada a um projeto real. A execução focada
`flutter test --no-pub --reporter expanded test/income_sources_test.dart test/buttons_test.dart test/database_test.dart test/funding_allocations_test.dart test/demo_data_test.dart test/report_test.dart test/sync_engine_test.dart`
passou com **77 testes e 0 falhas**. O teste de widget cobre criação da fonte,
associação ao recebimento e persistência. `flutter analyze --no-pub` examinou o
projeto sem erros de compilação; listou **55 informações/depreciações**. A suíte
completa `flutter test --no-pub --reporter expanded` passou com **189 testes e 0
falhas**. A cobertura permanece não medida.

Na verificação da transferência entre contas, em 20/12/2026,
`flutter test --no-pub --reporter expanded --plain-name 'transferir saldo total zera a origem e realocar parte preserva o total' test/transactions_test.dart`
passou com **1 teste e 0 falhas**. Ele zera o saldo de origem, realoca parte do
montante entre outras duas contas, confirma o mesmo saldo total e garante que a
operação continua fora dos totais de receita/despesa.

Na implementação de texto de recibo, em 20/12/2026, o teste unitário
`flutter test --no-pub --reporter expanded test/receipt_text_parser_test.dart`
passou com **5 testes e 0 falhas**: total final versus subtotal, milhar/moeda
pt-BR, data inválida e campos ausentes. O arquivo foi executado primeiro e deu
Red por ausência do parser. O teste de interface foi executado primeiro e falhou
por falta do botão; após a implementação,
`flutter test --no-pub --reporter expanded test/buttons_test.dart` passou com
**11 testes e 0 falhas**, incluindo sugestões editáveis e a opção explícita de
guardar o texto bruto. A suíte completa, repetida após estas mudanças,
`flutter test --no-pub --reporter expanded`, passou com **197 testes e 0 falhas**.
`flutter analyze --no-pub` listou **55 informações/depreciações** e nenhum erro
de compilação. Ainda não há foto/OCR e a cobertura não foi medida.

Na correção da restauração do perfil demo, em 20/12/2026,
`flutter test --no-pub --reporter expanded test/providers_test.dart` passou com
**2 testes e 0 falhas**. O novo caso confirma seleção não definida, seleção demo
persistida após reinício e retorno explicitamente gravado ao perfil real. A
suíte completa repetida após a correção, `flutter test --no-pub --reporter
expanded`, passou com **198 testes e 0 falhas**. `flutter analyze --no-pub`
examinou o projeto sem erros de compilação; indicou 55 informações/depreciações
preexistentes, com retorno 1 por esses itens informativos. Cobertura segue não
medida.

Na descoberta e acesso ao modo demo, em 20/12/2026, o novo teste
`panorama vazio oferece o demo no início da página` foi executado primeiro e
falhou porque a chamada não existia. Após reutilizar o botão de demo no topo,
`flutter test --no-pub --reporter expanded test/screens_smoke_test.dart` passou
com **14 testes e 0 falhas**. A suíte completa, repetida após a mudança,
`flutter test --no-pub --reporter expanded`, passou com **199 testes e 0
falhas**. Cobertura não medida.

Na conta de benefício CDL e atualização reativa do saldo, em 20/12/2026,
o teste `conta de benefício mostra saldo e abate compras sem crédito` foi
executado primeiro e falhou porque a conta ainda não existia no seletor. Após
adicionar o tipo e ligar o provider a uma query Drift observável, ele passou
com **1 teste e 0 falhas**: cria saldo separado, registra carga de 10.000
centavos, debita compra de 1.250 centavos e exibe 8.750 centavos sem criar
cartão/fatura. O conjunto focado
`flutter test --no-pub --reporter expanded test/accounts_test.dart
test/database_test.dart test/demo_data_test.dart test/transactions_test.dart
test/funding_allocations_test.dart` passou com **70 testes e 0 falhas**. A
suíte completa repetida após a mudança passou com **200 testes e 0 falhas**.
`flutter analyze --no-pub` examinou o projeto sem erros de compilação; mantém
55 informações/depreciações. A medição inicial de cobertura está registrada
abaixo.

Linha de base estrutural em 20/12/2026: `flutter test --no-pub --coverage
--reporter compact` passou com **200 testes e 0 falhas** e gerou
`coverage/lcov.info` (31 arquivos-fonte). Contagem direta das entradas LCOV
`DA`: **6.170/11.744 linhas executáveis cobertas (52,54%)**. O relatório padrão
não trouxe contadores de função nesta execução; não inferir essa métrica. Este
percentual mistura código de domínio, UI e bootstrap e não mede a qualidade das
asserções nem garante cobertura das regras financeiras, migrações ou integração
Supabase real. Usar como referência inicial, depois priorizar lacunas por risco.

Na migração para schema Drift v6 e anexos locais de recibo, em 20/12/2026,
`flutter test --no-pub --reporter expanded test/receipt_attachment_test.dart
test/database_test.dart` passou com **19 testes e 0 falhas**; depois
`flutter test --no-pub --reporter expanded test/buttons_test.dart` passou com
**13 testes e 0 falhas**. Os casos cobrem gravação e substituição da imagem,
remoção, atomicidade no arquivo vazio/maior que 8 MB, preservação na lixeira
até purge, ausência na lista de sync, migração v3→v6, seleção/salvamento pelo
formulário e mensagem quando o picker falha. A suíte completa posterior,
`flutter test --no-pub --reporter compact`, passou com **206 testes e 0 falhas**.
`flutter analyze --no-pub` não listou erros; as informações/depreciações do
Flutter 3.50.3 permanecem. Build web e seleção em aparelho são verificações de
plataforma separadas.
