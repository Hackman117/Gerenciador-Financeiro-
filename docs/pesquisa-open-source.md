# Pesquisa open source — FinaMind

Este documento registra pesquisas de soluções abertas para orientar a implementação do FinaMind. Antes de cada função nova, ampliação relevante ou dependência, procure alternativas equivalentes, registre evidências e decida se vale adotar, adaptar, usar só como referência ou rejeitar. Aprender com implementações existentes é desejável; importar código sem avaliação não é.

## Avaliação: recibo fictício no modo demonstração

**Data consultada: 20/12/2026.** Escopo: demonstrar anexos de compra com dados totalmente inventados, offline e sem adicionar dependência. A infraestrutura local já tem a tabela `receipt_attachments`, associada a uma transação e excluída da sincronização Supabase.

| Referência | Evidência, licença, manutenção e compatibilidade | Decisão |
|---|---|---|
| [moshaddaque/flutter-snapbill](https://github.com/moshaddaque/flutter-snapbill) (`main`, consultado em 20/12/2026) | Flutter, Riverpod, SQLite e `image_picker`; README descreve anexos de recibo, dados seed e testes unit/widget. A página consultada mostra 3 commits e não expõe arquivo de licença no inventário. Não há OCR; o README relata persistência por caminho local, diferente do BLOB SQLite usado aqui. | **Referência comportamental apenas**: anexar foto no fluxo de despesa. Não copiar código por licença não verificável e pouca evidência de manutenção. |
| [HuuThai127/ocr-expense-tracker](https://github.com/HuuThai127/ocr-expense-tracker) (`main`, consultado em 20/12/2026) | Flutter, SQLite e ML Kit local; a página mostra 9 commits, zero stars/forks e um README que descreve revisão manual, exemplos visuais e testes de parser/DB. A licença não ficou clara no material consultado; o parser de valores está centrado em VND e não é compatível diretamente com BRL. | **Referência comportamental apenas**: manter OCR local como sugestão e exigir revisão humana. Não copiar código ou parser sem licença clara e adaptação/testes BRL independentes. |
| Implementação do FinaMind | Drift já persiste uma imagem por transação em BLOB local, com limite de 8 MB; teste existente cobre anexar, substituir, remover e validar tamanho. | **Implementar independentemente sem pacote**: asset pequeno com aviso visível “CUPOM FICTÍCIO / SEM VALOR FISCAL”, copiado para a despesa demo “Supermercado do mês”. Teste de seed confirma vínculo, bytes e MIME. O arquivo não é sincronizado. |

As páginas públicas consultadas são [SnapBill](https://github.com/moshaddaque/flutter-snapbill) e [OCR Expense Tracker](https://github.com/HuuThai127/ocr-expense-tracker). Não foi reutilizado código externo.

Para indicar anexos na listagem, SnapBill documenta tanto histórico quanto detalhe de despesa com anexo, e OCR Expense Tracker descreve um histórico de recibos, mas as páginas consultadas não especificam um ícone de estado por linha. Essas telas servem apenas como referência de navegação lista → detalhe; o FinaMind implementa um indicador próprio com texto acessível e consulta reativa que lê somente IDs, sem trazer BLOBs para cada linha. Não foi adicionada dependência.

## Critérios obrigatórios

Para cada necessidade, registre:

1. **Problema e escopo**; pesquise o código e testes do FinaMind para evitar duplicação.
2. **Alternativas**: repositórios/documentação, revisão ou versão examinada e data. Prefira fontes primárias compatíveis com a stack atual.
3. **Qualidade verificável**: comportamento/contratos, atividade/releases, licença/avisos, dependências, testes/CI, vulnerabilidades conhecidas, tratamento de dados e segurança.
4. **Compatibilidade e custo**: Flutter/Dart, Riverpod, Drift/SQLite, Supabase e offline; tamanho, manutenção, migração, plataformas e operação.
5. **Decisão**: adotar pacote, adaptar padrão, usar como referência ou rejeitar; explique por quê e como validar por testes.

Não use estrelas, downloads ou texto promocional como prova de qualidade. Revise licença e origem antes de copiar; preserve avisos e atribuição exigidos. Inspecione código baixado antes de executá-lo. Se licença/procedência for incerta, implemente de forma independente. Uma pesquisa anterior só vale se necessidade, versão e compatibilidade continuarem iguais.

## Avaliação: GIF de navegação para documentação

**Data consultada: 20/12/2026.** Escopo restrito a gerar um artefato visual temporário para o README, a partir de capturas do app; não adicionar tecnologia ao Flutter nem ao produto.

| Referência | Evidência e licença | O que pode ensinar | Decisão para FinaMind |
|---|---|---|---|
| [mattdesl/gifenc](https://github.com/mattdesl/gifenc) 1.0.3 | JavaScript puro, suporte declarado a GIF animado, Node e navegador; MIT; nenhuma dependência de runtime. O repositório tem testes de geração Node, mas se descreve como WIP e a atividade pública mais recente encontrada foi em 19/09/2024. O pacote e trechos de `src/index.js`/LZW foram inspecionados antes da execução. | Codificação em quadros completos, paleta indexada, atraso e repetição configuráveis. | **Usar só para este artefato**, numa instalação temporária fora do repositório. O escopo pequeno e sem dependências justifica o uso apesar da manutenção esparsa; não incluir no app nem copiar código-fonte. |
| [pngjs/pngjs](https://github.com/pngjs/pngjs) 7.0.0 | MIT, JavaScript sem dependências; documentação descreve decoder síncrono, testes com PNG Suite e histórico de 259 commits observado na consulta. O parser entregue no pacote foi inspecionado. | Ler as capturas PNG sem adicionar ferramentas nativas ou modificar os originais. | **Usar só na conversão temporária**, fora do app e do `pubspec`; removível após a tarefa. |

O GIF `docs/screenshots/demo-tour.gif` deriva das capturas reais revisadas `dashboard-demo.png`, `transacoes-demo.png` e `cartoes-demo.png`, reduzidas a 720×500 e 128 cores para limitar tamanho. O artefato ocupa cerca de 52 KB. Nenhum pacote, script de geração ou código dessas bibliotecas foi adicionado ao produto.

## Avaliação inicial: sincronização opcional

**Data consultada: 19/12/2026.** Escopo: sincronizar SQLite local com Supabase/PostgreSQL sem exigir conexão e receber avisos entre aparelhos. FinaMind usa `supabase_flutter` 2.x e tem migração SQL inicial própria; sync real entre duas instalações ainda não foi verificado.

| Referência | Evidência e licença | O que pode ensinar | Decisão para FinaMind |
|---|---|---|---|
| [supabase/supabase-flutter](https://github.com/supabase/supabase-flutter) e [exemplos oficiais](https://github.com/supabase/supabase-flutter/blob/main/examples/README.md) | SDK oficial, MIT; documentação cobre Flutter, Auth e Realtime. O README informa que `main` está na linha v3 e que exemplos v2 podem não compilar com ela. | Uso do SDK, autenticação e canais junto ao stack Supabase. | **Referência preferida** para APIs; usar docs/exemplos da linha v2 compatível com `supabase_flutter 2.18.0`, sem transplantar `main` cegamente. Ainda é necessário testar migração/RLS num projeto real. |
| [Karthikshabari/PersonalPlanner](https://github.com/Karthikshabari/PersonalPlanner) | Flutter, Drift/SQLite e Supabase opcional; README descreve local-first/outbox. Na consulta: MIT, 207 commits, 35 stars e 4 forks; números não provam robustez. | Comparar outbox e configuração numa stack próxima. | **Só referência de desenho** por ora. Inspecionar revisão, código, histórico, dependências e testes antes de adaptar. Não importar serviço/dependência por semelhança. |
| [FLAMA100/patchsync](https://github.com/FLAMA100/patchsync) | README declara MIT e propõe outbox persistente, HLC, tombstones, cursores e testes de caos/conformidade. Na consulta: 1 commit, 0 stars e 0 forks. | Conceitos/casos difíceis para avaliar retry, ordenação, conflitos e exclusões. | **Referência conceitual, não dependência recomendada**: evidência pública limitada. Não adotar HLC/protocolo até mostrar necessidade e validar código, segurança e testes. |
| [adamblansett/flutter-offline-first-starter](https://github.com/adamblansett/flutter-offline-first-starter) | Licença MIT; no GitHub, 5 commits, 0 stars e 0 forks. O README declara 96 testes e descreve outbox, recuperação após crash, jitter, checkpoints/cursor e testes de integração. O próprio README chama o projeto de starter educacional, alerta para perda de dados/clock skew e não garante zero perda. | Checklist de cenários de falha, recuperação de operações em voo, sincronização por cursor e teste de falhas/reconexão. | **Referência de teste/desenho, não dependência**: atividade pública ainda pequena e evidência de testes vem do README, não foi reproduzida aqui. Adotar ideias só após prova no contexto do FinaMind; não importar camadas, SQLCipher ou transporte HTTP próprios. |

### Conclusão

A arquitetura atual permanece adequada como primeira versão: Drift/SQLite local e Supabase opcional com autenticação, RLS e Realtime. Não há evidência suficiente para trocar o mecanismo de sync ou adicionar biblioteca. PersonalPlanner e o starter offline-first justificam avaliar outbox persistente se testes reais demonstrarem perda de alterações no desenho atual. O starter lista boas verificações (retomada após crash, falhas parciais, cursor, tombstones e sessão concorrente), mas não é evidência suficiente para adotar seu código. PatchSync divulga testes de caos com relógios em ±6 horas, mas tem um único commit e não traz integração pronta com o schema tipado Drift/RLS do FinaMind. Antes de mudar o protocolo, reproduzir esses casos no nosso domínio (incluindo campos financeiros indivisíveis) e validar PostgreSQL/Supabase real, isolamento entre contas e falhas parciais. Realtime é aviso; leitura e autorização continuam na API/RLS.

## Avaliação complementar: testes do adaptador Supabase

**Data consultada: 20/12/2026.** Ao procurar um teste de integração de cliente que não dependesse de Docker, encontrei os helpers oficiais `supabase_test` e o predecessor `supabase_testing`. Eles stubam respostas HTTP e registram pedidos no cliente real; o Realtime tem transporte em memória segundo a documentação. Porém, os metadados publicados de `supabase_test 0.4.3` e `supabase_testing 0.1.1` declaram dependência em `supabase 3.0.0-dev.2`, enquanto FinaMind usa `supabase_flutter 2.18.0`. Logo, **não são compatíveis com a versão atual sem trocar a linha principal do SDK**. Decisão: não adicionar nem forçar resolução; manter os testes existentes com a interface `SyncTransport`. Reavaliar os helpers oficiais quando o projeto atualizar o SDK e validar compatibilidade, ou quando houver uma alternativa mantida para v2. O SDK v3 e a migração em andamento não são motivo suficiente para atualização incidental.
## Aprendizados dos repositórios vizinhos

A regra adapta `App-de-estudos-SOAA-main/AGENTS.md`: pesquisar equivalentes mantidos, comparar licença/dependências/testes/segurança/compatibilidade, inspecionar antes de executar e anotar aceitos/rejeitados. De `gerenciador_de_treino-app`, aproveitamos migrações aditivas, testes por camada e preservação de dados históricos. Não importamos Tauri/Rust/React do SOAA nem Android/Kotlin/Room do gerenciador de treino: as restrições são diferentes.

## Registro para próximas funções

Adicionar uma avaliação datada ao começar cada função ou dependência relevante. Se não houver alternativa, registrar onde pesquisou e por que não encontrou algo adequado. Atualizar a decisão se mudar escopo, plataforma ou versão da stack.

## Avaliação: dados de demonstração financeira

**Data consultada: 20/12/2026.** Escopo: um exemplo local, claramente fictício,
com séries temporais, fontes de renda, saldo de benefício, cartões e contas
que alimentem telas e gráficos sem contaminar dados reais.

| Referência | Evidência, licença e limites | Decisão |
|---|---|---|
| [pnowy/sknerus](https://github.com/pnowy/sknerus) (`main`, consultado em 20/12/2026) | README descreve gerador com cerca de 2,5 anos, categorias e fontes diversas, sazonalidade e datas relativas. O repositório declara MIT e expõe config/demo em JSON; não há autenticação embutida, testes de demo não foram localizados no README e não há release/tag identificado na página consultada. A stack TanStack/JSON não encaixa no Drift. | **Referência de desenho**: variedade temporal, períodos atuais sempre preenchidos, dados plausíveis e seed que não sobrescreve banco existente. Não copiar gerador, JSON nem código; FinaMind mantém dados fictícios no banco demo separado. |
| [Sadam452/spendWise](https://github.com/Sadam452/spendWise) (`main`, consultado em 20/12/2026) | Flutter, SQLite local e renda com descrição de fonte. O README documenta `flutter test`, mas o repositório mostrado tem sete commits e a página consultada não identifica uma licença clara; segurança/robustez não foram validadas. | **Rejeitar reuso de código** por procedência/licença insuficientemente verificável e pouca evidência de manutenção. A ideia de fonte explícita reforça que categoria e descrição no demo ainda não substituem modelagem real de origem no produto. |
| [AHS-Mobile-Labs/finzo](https://github.com/AHS-Mobile-Labs/finzo) (`main`, consultado em 20/12/2026) | Flutter, SQLite, MIT, contas, receitas, gráficos e cartões; o README declara Dart `^3.11.1`, compatível em princípio com o Dart do projeto, mas usa Provider/sqflite e não apresenta evidência de um gerador/demo equivalente. | **Referência de telas e fluxos**, não solução de seed. Não trocar Riverpod/Drift nem adicionar pacote para uma necessidade de dados fictícios. |

### Decisão aplicada

Adaptar ideias de demo abrangente, sem dependência nova nem cópia de código:

- manter datas ancoradas no mês atual e dados em centavos;
- distinguir Bolsa Família como receita fictícia com categoria `Benefícios`;
- mostrar crédito mensal CDL e compras debitadas de uma conta separada, para que o saldo restante seja calculado pelo ledger;
- representar dois cartões ativos e um inativo, além de transferências entre contas com nota explícita;
- testar idempotência, quantidade e coerência dos saldos no Drift.

Isso torna a demonstração mais representativa. A atribuição explícita foi implementada
em seguida, preservando o perfil demo local e cobrindo soma exata e parcelas não atribuídas.

## Avaliação: atualizar relatórios ao trocar o banco ativo

**Data consultada: 20/12/2026.** Ao abrir o app, alternar da base principal para
o perfil demo e entrar em Relatórios, a tela podia continuar exibindo o resumo
calculado na base primária. A causa observada foi o `Future` criado uma vez no
`initState`, sem observar `databaseProvider`.

| Referência | Evidência e compatibilidade | Decisão |
|---|---|---|
| [Riverpod: Refs / `watch`](https://riverpod.dev/docs/concepts2/refs) e [repositório Riverpod](https://github.com/rrousselGit/riverpod) | Documentação oficial orienta `ref.watch` para que UI e providers se reconstruam quando a dependência muda; o repositório oficial é MIT. FinaMind já fixa `flutter_riverpod 3.4.3` em `pubspec.lock`. | **Usar API já instalada**, sem pacote adicional: o widget observa o `databaseProvider` ativo e recalcula o resumo quando a identidade da base muda. Um teste widget reproduz primário → demo e verifica totais distintos. |
| [Personal finance tracker SpendWise](https://github.com/Sadam452/spendWise) | Flutter e Provider; a página não demonstra a troca de uma conexão ativa mantendo uma tela de relatório montada, e licença clara não foi localizada. | **Não usar para corrigir o defeito**; não há evidência aplicável suficiente. |

Sem alterar Drift, query de relatório ou esquema financeiro: a correção mantém o
contrato local-first e deixa o estado derivado depender da base atual. Os testes
de widget cobrem o caso Red → Green.

## Avaliação: atribuir despesas às receitas de origem

**Data consultada: 20/12/2026.** Escopo: relacionar uma despesa a uma ou mais
entradas de renda, em centavos, permitir que a soma das parcelas corresponda ao
total da despesa e mostrar a origem sem inferir pela conta pagadora.

| Referência | Evidência, licença e compatibilidade | Decisão |
|---|---|---|
| [mtotschnig/MyExpenses](https://github.com/mtotschnig/MyExpenses) (`master`, consultado em 20/12/2026) | Repositório Android nativo, licença GPL-3.0, 18.562 commits e atividade contínua no histórico público; documentação do produto anuncia divisão de uma transação em várias categorias. Seu contrato observado é divisão categorial, não vínculo a recebimentos. Arquitetura Java/Android não integra Flutter/Riverpod/Drift; não foi encontrada evidência de política de origem de renda ou de sincronização que possamos reutilizar. | **Referência comportamental somente**: tratar parcelas explícitas como partes de um valor e validar total exato. Não copiar código GPL nem incluir dependência Android. FinaMind precisa manter origem ligada a uma receita/recebimento e validar disponibilidade por conta própria. |
| Implementação FinaMind após a mudança (Drift v4, 20/12/2026) | `funding_allocations` liga uma despesa a um ou mais lançamentos de receita; regra de soma exata, disponibilidade e edição transacional; demo, relatório/PDF e sync incluem as alocações. Migração local v3→v4 testada; SQL remoto versionado, ainda sem validação num projeto Supabase real. | **Adaptar a ideia, implementar independentemente**: modelo relacional pequeno e sem dependência externa. Testes focados passaram cobrindo persistência, disponibilidade, exclusão/restauração, relatório, demo e serialização de sync. |

### Decisão aplicada

Não há evidência examinada de solução aberta compatível que modele exatamente
esse vínculo. Implementar de forma independente: aceitar zero ou mais parcelas;
quando houver atribuição, somar exatamente o gasto; não atribuir mais de uma
vez o mesmo valor da receita; manter saldo sem origem como “não atribuído”.
Relatórios distinguem gasto atribuído por recebimento de gasto sem origem; a UI e o
PDF não inferem origem pela descrição, categoria ou nome da conta. Continua pendente
uma entidade nomeada para agrupar vários recebimentos (por exemplo, uma fonte
recorrente) e sua consolidação nos relatórios.

## Avaliação inicial: OCR de recibos no dispositivo

**Data consultada: 20/12/2026.** A captura/seleção de imagem e a extração de texto
devem continuar locais e assistidas; o OCR só sugere campos para revisão.

| Referência | Evidência, licença e compatibilidade | Decisão |
|---|---|---|
| [google_mlkit_text_recognition](https://pub.dev/packages/google_mlkit_text_recognition) 1.0.3 | Pacote Flutter MIT, publicado pelo publisher `flutter-ml.dev`; ponte para ML Kit nativo e declara somente Android/iOS, não web. A página informa que o plugin não é patrocinado nem mantido pelo Google, requer Android minSdk 21 e iOS 15+, e avisa que produção é responsabilidade do consumidor. | **Candidato para Android/iOS; ainda não adotar**. Precisamos inspecionar a revisão Git, dependências/transitivas, licença nativa, suporte ao SDK desta máquina e validar tamanho/qualidade em recibos. A incompatibilidade web exige parser manual/entrada de texto no navegador ou outro adaptador, sem serviço remoto por padrão. |

Não adicionar dependência nem chamar OCR automaticamente nesta etapa. Implementar
primeiro o contrato de texto/resultado editável e fixtures determinísticas; depois
isolar o OCR atrás de uma interface de plataforma e só conectar a implementação
nativa após a revisão completa da origem/licenças e teste em dispositivo. OCR não
deve criar uma transação até confirmação explícita.

## Avaliação: transferências entre contas

**Data consultada: 20/12/2026.** Escopo: movimentar dinheiro entre contas do
usuário sem contar a transferência como receita ou despesa, inclusive ao zerar a
conta de origem e depois realocar parte do saldo.

| Referência | Evidência, licença, manutenção e compatibilidade | Decisão |
|---|---|---|
| [Actual Budget: transfers](https://github.com/actualbudget/docs/blob/master/docs/transactions/transfers.md) | A documentação descreve uma transferência ligada entre duas contas, cria o lançamento correspondente no destino e diz que transferências entre contas no orçamento não recebem categoria porque o dinheiro não saiu do conjunto de contas. O repositório principal `actualbudget/actual` usa MIT e publicou release em dez/2026; o repositório separado `actualbudget/docs` foi arquivado em nov/2025. TypeScript/SQLite não se integra ao Flutter/Drift daqui. | **Referência comportamental apenas**: manter as duas pontas como uma transferência sem categoria e não inflar renda/despesa. Não copiar código; cobrir saldo zerado, realocação e total com teste Drift próprio. |
| Implementação local do FinaMind | Uma linha `transactions` armazena conta de origem, destino, quantia em centavos e tipo `transfer`; agregações debitam a origem e creditam o destino, e os totais por tipo excluem transferência. | **Manter o modelo de uma linha** para esta arquitetura local, com teste de saldo total realocado. Não há necessidade demonstrada para uma tabela ou pacote novo. |

Para o pedido de acompanhar “um Pix de uma conta para outra”, o registro manual existente atende ao escopo: a pessoa informa conta de origem/destino e usa descrição/nota para anotar Pix. Não adicionamos coluna “meio de pagamento”, dependência ou integração com instituição financeira: hoje o app não importa extratos nem confirma pagamentos, portanto esses dados dariam aparência de integração sem evidência real. Se filtros por canal ou importação forem pedidos, reavaliar o modelo antes de ampliar o formulário.

### Decisão aplicada

Acrescentar um caso de regressão com 6.000 centavos na conta de origem,
transferência integral para uma carteira e nova realocação parcial à poupança.
Verificar origem em zero, saldos finais de 3.500/2.500, total consolidado
inalterado e ausência de receita/despesa. A implementação existente passou sem
alteração funcional.

## Avaliação: fontes de renda reutilizáveis

**Data consultada: 20/12/2026.** Escopo: registrar uma origem nomeada (por
exemplo, salário, Bolsa Família ou benefício CDL), associar vários recebimentos
à mesma origem e consolidar receita e gastos atribuídos.

| Referência | Evidência, licença e compatibilidade | Decisão |
|---|---|---|
| [Sadam452/spendWise](https://github.com/Sadam452/spendWise) (`main`, consultado em 20/12/2026) | O README descreve um campo `source` em cada entrada de renda e armazenamento local SQLite em Flutter. A página mostra sete commits, zero stars e nenhum arquivo de licença visível; testes são mencionados no README, mas não comprovam cobertura da regra de origem. | **Somente referência de comportamento**: pedir origem explícita no recebimento. Não copiar código por licença/proveniência não verificável e pouca evidência de manutenção. Um texto livre na linha, como no exemplo, não fornece entidade estável para consolidar recebimentos mensais. |
| [AHS-Mobile-Labs/finzo](https://github.com/AHS-Mobile-Labs/finzo) (`main`, consultado em 20/12/2026) | Flutter/SQLite, licença MIT declarada e receitas/despesas por conta e categoria; a página consultada não descreve uma entidade ou agregação de fonte de renda. | **Não usar para este requisito**: compatível em partes, sem evidência de modelagem de origem reutilizável. |
| Implementação do FinaMind (Drift v4, antes da mudança) | Despesas podem apontar para cada transação de receita por `funding_allocations`, mas transações não têm origem nomeada reutilizável. O editor cria receita sem agrupamento e relatórios mostram o texto da transação. | **Base para mudança independente**: entidade `income_sources` e FK opcional em recebimentos; não inferir vínculos existentes por descrição/categoria. |

### Decisão aplicada

Adicionar tabela Drift versionada com migração aditiva, manter `income_source_id`
opcional para receitas antigas ou não categorizadas, permitir criar/selecionar a
fonte no editor e consolidar recebidos e gastos atribuídos por essa fonte. Não
adicionar pacote ou importar código externo. Sync remoto terá migração SQL própria
com RLS por usuário; a migração local continua suficiente para uso offline.

## Avaliação: leitura de recibo textual com confirmação

**Data consultada: 20/12/2026.** Escopo: colar texto em uma despesa no web e
sugerir comércio, data e total em centavos; permitir revisar antes de gravar e
não sincronizar o recibo bruto sem escolha explícita.

| Referência | Evidência, licença, manutenção, segurança e compatibilidade | Decisão |
|---|---|---|
| [xj16/pocketscan](https://github.com/xj16/pocketscan) (`main`, consultado em 20/12/2026) | Repositório MIT; 11 commits, dois stars e dois forks na página consultada, portanto ainda pouca evidência de manutenção sustentada. README descreve parser heurístico independente de Android/OpenCV, priorização de total final sobre subtotal/imposto, formatos monetários e corpus dourado de 14 recibos anonimizados com testes JVM, XCTest e JS parity. A implementação principal é Kotlin/Swift, não Dart; parser reporta moeda múltipla e campos associados a formatos US/EU/TR, não uma cobertura específica do BRL. | **Adaptar ideias, não código**: parser puro determinístico, corpus de fixtures e prioridade por rótulo explícito. Independente de plataforma para funcionar na web; adaptar separadores e rótulos pt-BR de modo próprio. A evidência de manutenção é limitada e não justifica dependência. |
| [Ducs2005/expenseTracker (ReceiptWise)](https://github.com/Ducs2005/expenseTracker) | README anuncia OCR offline e heurísticas de revisão em Flutter, mas a página consultada exibe só dois commits e não uma licença clara; moeda VND e fluxo Android não se encaixam em FinaMind. | **Rejeitar reuso de código**: procedência/licença pouco claras e adequação baixa. Só reforça o padrão de revisão humana antes de salvar. |
| [google_mlkit_text_recognition](https://pub.dev/packages/google_mlkit_text_recognition) 1.0.3 | MIT, mas ponte nativa declarada para Android/iOS e não para web; não patrocinado/mantido pelo Google conforme registro anterior nesta pesquisa. | **Não adicionar nesta etapa**: texto manual no navegador não depende de OCR e mantém o mesmo contrato de campos revisáveis. Reavaliar separado para Android/iOS após revisar dependências e validar em dispositivo. |

### Decisão aplicada

Implementar um parser Dart independente, com testes para rótulos finais, subtotal,
formatos de moeda pt-BR, data inválida e texto sem total. O editor de despesa
preenche sugestivamente descrição, data e valor, mas não salva sozinho. O texto
completo permanece fora das observações por padrão; uma caixa explícita permite
incluí-lo, avisando que observações podem participar do sync Supabase. Imagens e
OCR nativo continuam fora desta etapa.

## Avaliação: persistir a seleção do perfil de demonstração

**Data consultada: 20/12/2026.** Escopo: manter o perfil demo ativo ao reiniciar
o app, sem reativá-lo depois de a pessoa escolher voltar ao perfil real.

| Referência | Evidência e compatibilidade | Decisão |
|---|---|---|
| [Persistência offline do Riverpod](https://riverpod.dev/docs/concepts2/offline) | A documentação explica persistir estado de providers entre reinícios, mas classifica a API como experimental e diz que ela não substitui a camada de acesso ao banco; menciona storage Sqflite, o que exigiria integração/pacotes próprios e não corresponde diretamente ao Drift multi-plataforma existente. | **Usar só como referência**: persistência de seleção é necessária, mas não adicionar a API experimental nem outro armazenamento. Gravar a escolha explícita na tabela `settings` do perfil real já aberto pelo app. |
| FinaMind (Riverpod + Drift) | O perfil demo já é banco Drift separado e `settings` é persistente; antes do ajuste a seleção ativa só existia no `StateProvider`, portanto o reinício voltava ao perfil primário mesmo com dados demo intactos. | **Adaptar localmente**: guardar `demo`/`real` no banco primário, validar que o banco demo está carregado e restaurar a seleção durante o bootstrap. Sair do demo grava `real`; manter o banco fictício armazenado não força a reentrada. Sem dependência, migração de schema ou cópia de código. |

### Decisão aplicada

O bootstrap consulta a seleção persistida e ativa o banco de demonstração só
quando a escolha é `demo` e o seed fictício está válido. Teste cobre seleção
ausente, ativa e explicitamente encerrada. A interface preserva a troca imediata
e escreve a escolha antes de trocar o banco observado pelos providers.

## Avaliação: acesso ao demo no primeiro panorama vazio

**Data consultada: 20/12/2026.** Escopo: deixar a demonstração fácil de encontrar
quando a tela inicial ainda não tem movimentações.

| Referência | Evidência, licença e manutenção | Decisão |
|---|---|---|
| [Priyans-hu/dime-money](https://github.com/Priyans-hu/dime-money) | O README consultado descreve Flutter, Riverpod e Drift e lista um `EmptyState` compartilhado. A página indica GPL-3.0; o resultado consultado mostra baixa atividade pública (2 stars) e não apresenta histórico de release que valide a manutenção do componente. | **Referência visual apenas**: um estado vazio reutilizável ajuda a explicar o próximo passo. Não copiar componente nem trazer dependência/licença GPL; não há evidência de um fluxo de demo equivalente. |
| UI do FinaMind | O dashboard já tinha `EmptyState` e botão de demo em “Últimas movimentações”, abaixo de gráficos e cartões. A tela vazia aberta no navegador começava pelo panorama sem atividade e não mostrava o CTA na primeira dobra. | **Reutilizar o componente local**: colocar uma chamada curta e o mesmo botão no topo quando não houver movimentações, mantendo o perfil real isolado. Sem dependência nova ou código externo. |

### Decisão aplicada

Adicionar “Veja o FinaMind em ação” no topo do dashboard sem movimentações,
com explicação de que os exemplos são fictícios e o perfil real fica separado.
O teste de widget cobre a presença do texto e do botão antes do seed; o fluxo de
carregamento existente continua carregando o banco demo.

## Avaliação: contas de benefício com saldo independente

**Data consultada: 20/12/2026.** Escopo: diferenciar o saldo do cartão de cesta
básica CDL de um cartão de crédito e atualizar o saldo quando houver cargas e
compras.

| Referência | Evidência, licença, manutenção, segurança e compatibilidade | Decisão |
|---|---|---|
| [mtotschnig/MyExpenses](https://github.com/mtotschnig/MyExpenses) | O README descreve renda/despesa e várias contas; F-Droid lista GPL-3.0-only e versão 4.1.6 (13/12/2026), enquanto o GitHub mostra manutenção extensa (18.562 commits na consulta). É um app Android/Java, não Flutter/Drift. A descrição pública não indica um tipo de conta para benefício restrito. | **Referência comportamental somente**: manter saldos separados por conta e registrar movimentações de entrada/saída. Não copiar código (licença GPL e stack incompatível), não adicionar dependência e não presumir que a conta restringe categorias de compra. |
| Schema/contas do FinaMind | `accounts.type` já é texto livre; `transactions` representa renda e despesa sobre uma conta e `accountBalance` calcula o saldo. O cartão de crédito é entidade SQL própria com limite e parcelas. O provider antigo de saldo era uma leitura Future, então não reagia a alterações posteriores em transações. | **Adaptar sem migração**: adicionar tipo `benefit`, distinguir visualmente de crédito e observar mudanças em contas/transações para atualizar o saldo. Cargas e compras seguem no ledger existente e não criam limite ou fatura. |

### Decisão aplicada

Adicionar `benefit` ao seletor de tipos de conta e ao seed CDL. Reescrever a
consulta de saldo como uma leitura SQL agregada e observável por Drift, mantendo
contagem de saldo inicial, rendas, despesas e transferências. O teste de widget
reproduz a conta, uma carga de R$ 100, uma compra de R$ 12,50, saldo restante
R$ 87,50 e ausência de cartão de crédito vinculado.

## Avaliação: anexar foto local a uma transação

**Consulta em 20/12/2026.** Escopo: selecionar uma imagem no recibo, mantê-la
após salvar/reabrir a transação, suportar web e Android e não enviá-la no sync.

| Referência | Evidência, licença, atividade e compatibilidade | Decisão |
|---|---|---|
| [`image_picker`](https://pub.dev/packages/image_picker) 1.2.4, publicado pelo publisher `flutter.dev` | Pacote Flutter oficial com implementação declarada para Android, iOS, Linux, macOS, web e Windows. A página consultada lista Apache-2.0/BSD-3-Clause para pacote e implementação; a documentação orienta mover a imagem da câmera para armazenamento permanente e recuperar dados caso o Android encerre a Activity. A seleção do sistema evita permissões amplas de armazenamento, mas seleção por câmera/galeria precisa de validação em aparelho. | **Adotar apenas para seleção/captura**: limitar a imagem a 1600 px de largura/qualidade 80 na solicitação, validar tamanho final em 8 MB e manter bytes no dispositivo. Não usar OCR nesta etapa. Captura/seleção real e recuperação após encerramento Android continuam validação de dispositivo pendente. |
| [`Expense-ORC-app`](https://github.com/tinylinh/Expense-ORC-app) (`main`, README consultado em dez/2026) | Flutter local-first para recibos Android/iOS; descreve imagem copiada do cache do picker para diretório privado e caminho guardado em SQLite, com tela de revisão. A página não forneceu evidência verificável de licença nem de manutenção suficiente para reutilização; stack não cobre o fluxo web/WASM do FinaMind. | **Somente referência de comportamento**: não copiar código e não depender do armazenamento por caminho, cuja portabilidade web não se aplica diretamente. |
| [`iammujtaba44/jeb`](https://github.com/iammujtaba44/jeb) (`master`, consultado em dez/2026) | App Flutter local-first de despesas lista fotos opcionais de recibo e sync privado de arquivos; o repositório tem MIT visível, mas a página consultada mostra somente 1 estrela e não comprova adequação ao Drift, à base atual nem maturidade do fluxo de anexos. Usa BLoC/sqflite e sync próprio. | **Referência conceitual somente**: manter foto opcional e privacidade local; não copiar código nem importar a arquitetura/dependências. |
| Drift + SQLite/WASM já usado pelo FinaMind | O schema local tem migrações versionadas. `syncTables` é uma lista explícita de tabelas remotas; dados de cartão também ficam fora dela. SQLite suporta BLOB local, sem caminho de arquivo dependente de plataforma. | **Adaptar**: tabela `receipt_attachments` separada, uma imagem por transação, até 8 MB, migrada para v6 e excluída da lista de sync. Gravar/anexar/remover na mesma transação SQLite do lançamento; demo permanece em banco distinto. Isso pode aumentar o arquivo SQLite, mas evita arquivos órfãos e funciona no web WASM. |

### Decisão aplicada

No editor, selecionar/tirar uma foto continua opcional e campos do recibo ainda
exigem revisão e salvamento explícito. O byte array fica no Drift local, não nas
colunas sincronizadas, e pode ser removido ao editar. Exclusão lógica preserva
o anexo para restauração; exclusão física usa a relação local da transação.
Política de backup/exportação e OCR continuam itens separados.

## Avaliação: lista de compras local-first

**Data consultada: 20/12/2026.** Escopo: adicionar itens e quantidade, marcar o que já foi comprado, usar sem internet e não gerar automaticamente uma transação financeira.

| Projeto | Evidência e adequação | Decisão |
|---|---|---|
| [TomBursch/KitchenOwl](https://github.com/TomBursch/kitchenowl) | O README do repositório descreve app Flutter, listas, offline parcial e sincronização multiusuário. GitHub informa licença AGPL-3.0 e histórico de 1.804 commits na página consultada; é evidência de atividade relevante. O projeto inclui backend Flask, receitas e plano de refeições, o que excede uma lista dentro de finanças. | **Referência de produto somente**: adicionar rápido e marcar itens durante a compra. Não copiar código nem adotar o backend; AGPL e custo de integração não servem ao escopo atual. |
| [PatrykKozyra/smart-shopping-list](https://github.com/PatrykKozyra/smart-shopping-list) | Flutter, categorias, marcação na loja e resumo; a página mostra apenas 6 commits, 0 stars e não expõe licença no README apresentado. É mais próximo da interação, mas falta evidência de manutenção/licença clara. | **Rejeitar reuso de código**; não executar nem importar. A descrição funcional serve como referência de fluxo. |
| Drift já usado no FinaMind | Flutter/Riverpod/Drift, migração local, sincronização incremental com tombstones e RLS já existentes. Não exige pacote ou servidor novo. | **Implementar de forma independente** em `shopping_list_items`, com quantidade livre, estado marcado e exclusão lógica; manter compra e despesa financeira como ações separadas. |

### Decisão aplicada

A lista fica offline no SQLite e pode sincronizar quando o Supabase estiver configurado. A migração remota tem RLS por usuário, mas precisa ser aplicada e validada num projeto de teste antes de ativar esse fluxo com contas reais. Não há associação automática com receitas, despesas ou cartões.

O seed do modo demo carrega três itens fictícios em um lote Drift, com exemplos pendentes e um já marcado; isso permite explorar os dois estados sem criar transações financeiras. A implementação usa o schema e o banco demo isolado do FinaMind. KitchenOwl segue como referência de interação rápida e marcação; nenhum código ou dependência externa foi reutilizado.

## Avaliação: medir a demora de inicialização Web

**Data consultada: 20/12/2026.** Escopo: identificar se a demora observada após recarga acontece no locale, na abertura de cada banco Drift, na restauração de perfil ou na consulta do dashboard. Não alterar o protocolo de armazenamento nem incluir dados financeiros em logs.

| Referência | Evidência, licença, manutenção e compatibilidade | Decisão |
|---|---|---|
| [simolus3/drift — exemplo multiplataforma](https://github.com/simolus3/drift/tree/develop/examples/app) | Exemplo oficial Flutter/Dart usando Drift em Android, iOS, desktop e Web; herda licença MIT do repositório. O projeto principal mantém releases e testes de banco, e o README orienta compilar o worker Web e testar o Drift sem canais Flutter. É compatível com a stack e não requer copiar o app todo. O exemplo não fornece tempos por fase de bootstrap. | **Referência para testar e separar banco/plataforma**, não solução pronta de instrumentação. |
| [JakaSprout/flutter_base_app](https://github.com/JakaSprout/flutter_base_app) | README propõe Talker para logging, Drift/Riverpod e estrutura offline-first, mas a página consultada mostra somente um commit e não apresenta arquivo de licença no inventário. O logger acrescentaria dependência e configuração para este diagnóstico pequeno. | **Rejeitar como dependência** por manutenção/procedência insuficientes e custo desnecessário. |
| `Stopwatch` do Dart + saída de debug do Flutter | APIs já disponíveis no SDK, sem pacote, rede, segredo ou captura de valores do banco. Podem medir fases assíncronas e retornar o mesmo resultado ou propagar o mesmo erro. | **Implementar de forma independente e temporária**, condicionada a debug. Registrar somente nome da etapa, duração e tipo de erro; nunca nome de conta, saldo, descrição ou SQL. Remover ou reduzir a instrumentação após identificar a etapa lenta. |

Não foi copiado código externo nem alterado o esquema. A validação deve cobrir o helper temporal (sucesso e exceção), testes atuais de bootstrap/dashboard e uma recarga Web observada no log do `flutter run`.

## Avaliação: meta explícita de compra

**Data consultada: 20/12/2026.** Escopo: diferenciar “quero juntar dinheiro” de “quero comprar este item”, mantendo valor alvo, aportes e progresso no banco local.

| Referência | Evidência/licença/compatibilidade | Decisão |
|---|---|---|
| [Ezherielll/plan_wise](https://github.com/Ezherielll/plan_wise) | A busca do GitHub descreve app Flutter local-first com objetivos, depósitos e progresso automático; o README declara MIT. É referência de finanças mais próxima da stack e mantém meta de economia separada de orçamento. O estado de manutenção e compatibilidade de código com Drift precisa de revisão adicional; nada foi baixado/executado. | **Usar só como referência** para manter alvo + contribuições e separar o tipo do objetivo. Não copiar código. |
| [Pool-Of-Tears/GreenStash](https://github.com/Pool-Of-Tears/GreenStash) | App Android nativo sob MIT com valor alvo, depósitos/retiradas e histórico; não é Flutter nem multiplataforma do FinaMind. | **Referência de comportamento**; não trazer dependência ou arquitetura Android paralela. |
| Metas existentes no FinaMind | Drift já guarda valor alvo, prazo, aportes e progresso. Um `goal_type` aditivo distingue objetivos de compra e mantém bancos antigos como metas de economia. | **Estender o modelo atual**: opção “Compra” permite informar produto e custo; aportes continuam explícitos. Compra marcada como concluída não lança despesa automaticamente. Migração remota permanece opcional e protegida por RLS existente. |

### Decisão aplicada

Adicionar `goal_type` com valores `savings` (padrão) e `purchase`, migração local v7→v8 e migração Supabase aditiva. A tela sinaliza metas de compra e permite somar aportes; a realização da compra e o lançamento financeiro continuam ações separadas.

## OCR de recibos: Tesseract local no Android

Consulta de 20/12/2026: [`tesseract_ocr` 0.6.0](https://pub.dev/packages/tesseract_ocr/versions/0.6.0) declara BSD-3-Clause, oferece API Dart e possui testes no pacote; no Android usa Tesseract4Android 4.8.0 (Apache-2.0). A versão inspecionada inclui ajustes recentes de ciclo de vida Android e fila limitada. O modelo `por.traineddata` veio do projeto oficial [`tessdata_fast`](https://github.com/tesseract-ocr/tessdata_fast), Apache-2.0, arquivo de 1.982.756 bytes, SHA-256 `C4932B937207A9514B7514D518B931A99938C02A28A5A5A553F8599ED58B7DEB`. Os avisos estão em `docs/licenses/`.

Também foi considerada [`google_mlkit_text_recognition`](https://pub.dev/packages/google_mlkit_text_recognition), que declara Android/iOS mas não Web. A API ML Kit é atraente para OCR móvel, porém o pacote só entrega reconhecimento latino; não demonstra adequação superior a recibos portugueses, e incluir outro motor nativo aumentaria integração e superfície de plataforma. Decisão: adaptar Tesseract ao contrato já local-first, habilitado apenas no Android nativo. A seleção da foto continua explícita, os bytes são escritos num arquivo temporário local e removidos em `finally`; o texto serve de sugestão editável e nunca cria uma despesa automaticamente. Web/desktop continuam no fluxo de texto manual; não se usa o caminho Tesseract.js que buscaria CDN.

Testes locais cobrem disponibilidade Android, bytes encaminhados, limpeza em sucesso/falha e entrada vazia; um teste de widget verifica campos sugeridos e ausência de gravação automática. Ainda falta avaliar qualidade em imagens reais/fixas e validar atividade encerrada, câmera e galeria em Android físico. O modelo acrescenta aproximadamente 1,9 MB ao bundle Android.

## Schema Drift tipado para cartões e compras parceladas

**Consulta: 20/12/2026.** A documentação e o exemplo oficial de migrações Drift mostram tabelas Dart e alterações de schema executadas pela `MigrationStrategy`. O repositório `simolus3/drift` tem licença MIT; a publicação recente de versões e a versão já usada pelo app (`drift 2.35.x`) demonstram compatibilidade direta com Flutter/Dart. A documentação também enfatiza migrações explícitas para preservar dados ao evoluir o schema. Fontes: [exemplo oficial](https://github.com/simolus3/drift/blob/develop/examples/migrations_example/lib/database.dart), [API de migrações](https://drift.simonbinder.eu/migrations/api/), [licença MIT](https://github.com/simolus3/drift/blob/develop/LICENSE), [releases](https://github.com/simolus3/drift/releases).

Decisão: usar o Drift já instalado, sem novo pacote e sem copiar código. `credit_cards`, `purchases` e `purchase_parcels` passam a ter declarações tipadas com os nomes/colunas/inteiros existentes; a versão 9 registra o schema sem recriar tabelas já inicializadas pelo SQL antigo. O teste de v8→v9 deve confirmar que saldo/valores e timestamps de cartão, compra e parcela continuam idênticos. Permanecem como etapa posterior a troca gradual das queries SQL por APIs tipadas e a validação de todos os bancos históricos.

## CI Flutter no GitHub Actions

Consulta de 20/12/2026: [`subosito/flutter-action`](https://github.com/subosito/flutter-action) é uma action open source MIT, descreve suporte a runners Linux/macOS/Windows, tem histórico ativo (286 commits na página consultada) e documenta instalação por canal/versão com cache. É compatível com Flutter/Dart e não adiciona dependência ao app. Decisão: adotar `@v2` para preparar Flutter estável 3.50.3 em runner Ubuntu; workflow usa checkout v6, permissão somente `contents: read`, cancelamento de execuções redundantes, análise tolerando somente infos existentes, suíte completa e build web release. Não há segredo no workflow. Referências: [README/setup](https://github.com/subosito/flutter-action), [licença MIT](https://github.com/subosito/flutter-action/blob/master/LICENSE), [GitHub Actions checkout](https://github.com/actions/checkout).

O workflow foi versionado e a primeira execução hospedada no commit `2aec909` passou em 3min19s, cobrindo análise, 212 testes e build web. A execução hospedada seguinte (`a3998a7`) também passou em 2min47s e incluiu os ajustes de ferramenta Android e os testes até então existentes. O run `a74695e` foi cancelado pela concorrência configurada. A marca/favicons implementados depois desse commit ainda precisam da execução seguinte do CI. A suíte local mais recente levou 2min48s e o build web local 346,9s; manter os tempos sob observação.

## Ferramentas Android mínimas para Flutter 3.50

Consulta de 20/12/2026 à [documentação oficial de mudanças do Flutter 3.50](https://docs.flutter.dev/release/breaking-changes/android-build-tool-minimum-versions): mínimo AGP 9.1.1, Gradle 9.3.1, JDK 17 e KGP 2.4.10 quando aplicado; os valores recomendados no template 3.50 são AGP 9.3.1, Gradle 9.5.0 e KGP 2.4.20. A configuração anterior do app (AGP 9.1.0) falhou o build nativo e o Flutter avisou sobre Gradle 9.3.1. Decisão: alinhar os três arquivos às versões padrão do template e manter temporariamente `android.builtInKotlin=false`/`android.newDsl=false`, como recomenda a orientação para compatibilidade de KGP/DSL legados até migrar os plugins. Sem copiar código e sem novo pacote Dart. Próximo critério: APK debug compila e abre no emulador; validar também que nenhum plugin exige adaptação ao novo AGP.

O JDK 17.0.21.1 foi instalado de forma portátil em `E:\dev\java17` a partir do ZIP oficial da Microsoft; SHA-256 `a07e270f86aec056d9c2acf981eb64a38e30814dacfadbc5f80f31c55d5a4427` conferiu com o arquivo de checksum oficial. O download e extração ficaram fora do C:.

## Marca vetorial no shell e ícones do app

Consulta de 20/12/2026 às páginas de [`flutter_svg`](https://pub.dev/packages/flutter_svg), [licença MIT](https://pub.dev/packages/flutter_svg/license), [histórico de versões](https://pub.dev/packages/flutter_svg/changelog), [README/testes](https://github.com/flutter/packages/blob/main/third_party/packages/flutter_svg/README.md) e [repositório mantido pela equipe Flutter](https://github.com/flutter/packages/tree/main/third_party/packages/flutter_svg): a versão 2.6.0 é recente, cobre Android/iOS/web/desktop e suporta SVG 1.1. A compatibilidade com Flutter 3.50 está acima do mínimo documentado (3.44), e o projeto tem testes de exemplos e goldens. Um asset local confiável evita a superfície de SVGs arbitrários da rede. Porém, acrescenta o runtime/compiler `vector_graphics` e codec/compiler para exibir esta única marca. Decisão: rejeitar a dependência por enquanto; desenhar em `CustomPainter` somente o símbolo simples já documentado em `web/icons/finamind.svg`, sem copiar código externo nem adicionar pacote. Validar visualmente em dispositivos reais antes de alegar equivalência pixel a pixel.

Também foi avaliado [`flutter_launcher_icons`](https://pub.dev/packages/flutter_launcher_icons), MIT, versão 0.14.4, com utilitário multiplataforma, dependências pequenas, diretório de testes upstream e geração Android/iOS/web/desktop. O changelog consultado lista a última publicação em 10/06/2025, enquanto o repositório registra 404 commits; a configuração documentada recebe imagens PNG, e um issue de outubro de 2025 descreve ícones de flavors trocados em builds de produção. Decisão: não adotar nesta etapa: a origem visual disponível é SVG, seria necessária uma etapa de rasterização e o escopo desta correção é a marca dentro do shell e a identidade do favicon/manifest web. Os ícones PNG nativos Android/iOS continuam abertos até que a rasterização, redução e margem segura sejam validadas. Referências: [README e configuração](https://pub.dev/packages/flutter_launcher_icons), [changelog](https://pub.dev/packages/flutter_launcher_icons/changelog), [licença](https://github.com/fluttercommunity/flutter_launcher_icons/blob/master/LICENSE), [issue dos flavors](https://github.com/fluttercommunity/flutter_launcher_icons/issues/658).

### Ícone nativo Android com a marca vetorial existente


## Leitura concorrente das consultas do Panorama

Consulta de 20/12/2026: a documentação oficial Dart descreve `Future.wait` para iniciar operações assíncronas independentes e aguardar o conjunto; o texto é mantido em `dart-lang/site-www` sob BSD-3-Clause, compatível com o SDK declarado pelo app. O Drift já usado pelo FinaMind oferece futures e streams de consulta sem dependência nova; sua documentação observa que streams reexecutam consultas quando tabelas mudam. Para a leitura inicial, aguardar o primeiro valor de orçamento e metas é suficiente.

Decisão: adaptar o padrão oficial com `Future.wait<Object?>` na função do dashboard, iniciando em conjunto consultas independentes de saldo, totais, categorias, séries, contas, metas e recorrências. A escrita continua fora dessa função; os valores em centavos, datas e cálculos não mudam. O gasto agregado por categoria continua condicionado à existência de orçamento. Não copiar código externo nem adicionar pacote. O teste `carrega consultas independentes do Panorama em concorrência` mede se mais de uma leitura ficou ativa; a primeira execução falhou com pico 1, e passou após a alteração. Fontes: [guia oficial Dart para Future.wait](https://dart.dev/libraries/dart-async#waiting-for-multiple-futures), [fonte e licença do site Dart](https://github.com/dart-lang/site-www), [streams Drift](https://drift.simonbinder.eu/dart_api/streams/).

Limite da decisão: `Future.wait` permite sobreposição assíncrona, mas não garante paralelismo SQL no executor Drift. O teste confirma concorrência na camada provider, não uma redução específica de milissegundos em Web/WASM. Medir o navegador antes de declarar melhoria de tempo; se o executor serializar as operações, considerar uma consulta agregada única e testá-la preservando os valores existentes.

## Agregação do saldo total com Drift

**Consulta e versão:** 20/12/2026; Drift 2.35.1 já fixado pelo app. O projeto upstream `simolus3/drift` usa licença MIT, mantém API para consultas SQL e fornece `QueryInterceptor`/`interceptWith` como forma suportada de observar chamadas do executor. A documentação oficial mostra o interceptor aplicado a um executor e descreve seu uso para instrumentação, sem exigir outro pacote.

O teste de regressão criou quatro contas com receitas e contou consultas `SELECT` no `totalBalance()`: antes da mudança foram cinco (listagem + uma por saldo), e o teste falhou por essa razão. A implementação foi adaptada como uma consulta agregada no Drift. Não foi copiado código do projeto externo nem introduzida dependência. Compatibilidade: mesma API Drift/SQLite local, apropriada ao executor Web/WASM já usado. Segurança: os valores não são logados; o interceptor de contagem existe apenas no teste.

**Decisão:** adaptar o padrão de consulta agregada e o `QueryInterceptor` em teste. A licença MIT é permissiva; a API é mantida pelo projeto e os testes locais focados passaram. A asserção prova a redução de cinco leituras para uma no contrato desse método, não tempo de execução no navegador. Fontes: [documentação Drift sobre tracing e interceptors](https://drift.simonbinder.eu/examples/tracing/), [licença MIT do Drift](https://github.com/simolus3/drift/blob/develop/LICENSE).

## Aviso de múltiplas instâncias Drift para bancos separados

**Consulta: 20/12/2026.** Inspecionados os fontes das versões já fixadas no cache do projeto: `drift 2.35.1` e `drift_flutter 0.3.1`. O primeiro mantém o contador `_openedDbCount` por `runtimeType` da classe gerada e avisa ao criar mais de uma instância desse tipo. O aviso descreve risco quando ambas compartilham o mesmo `QueryExecutor`; ele não compara nomes físicos nem a identidade dos executores. O segundo abre a instância Web com o `databaseName` recebido. Os pacotes são open source sob MIT e são dependências existentes, compatíveis com Flutter/Dart/SQLite; não foi baixado nem executado código de terceiros nesta investigação.

No FinaMind, `AppDatabase` e `AppDatabase(name: 'finamind_demo')` eram bancos intencionalmente separados, mas de mesmo tipo Dart. Em vez de silenciar a proteção global, a adaptação criou `DemoDatabase extends AppDatabase` com construtor de teste próprio; nome e executor permanecem separados e as APIs/schema herdados são os mesmos. Testes verificam que é subtipo com `runtimeType` distinto e exercitam providers e telas sem o aviso. O teste não prova por si só isolamento físico no navegador, já coberto pelo nome local distinto e pela inspeção visual do demo; esse isolamento continua merecendo teste de integração específico.

**Decisão:** adaptar o mecanismo de identidade de tipo, sem copiar código upstream ou adicionar dependências. A fonte explica a heurística e a MIT permite estudar o projeto, mas a solução local é uma mudança independente e pequena. Além do subtipo de produção `DemoDatabase`, os testes usam subtipos para declarar bancos legados e instrumentados que coexistem com executores separados. A suíte completa passou com 231 casos e nenhum aviso Drift; os testes focados de banco e transações passaram com 18 e 24 casos. Referências: [fonte Drift 2.35.1](https://github.com/simolus3/drift/blob/drift-2.35.1/lib/src/runtime/api/db_base.dart), [fonte drift_flutter 0.3.1](https://github.com/simolus3/drift_flutter/blob/drift_flutter-v0.3.1/lib/src/web.dart), [licença MIT do Drift](https://github.com/simolus3/drift/blob/develop/LICENSE).

## Extração incremental do DAO de transações

**Consulta: 20/12/2026.** A documentação oficial do Drift recomenda `@DriftAccessor` para separar consultas por área e disponibiliza DAOs pelo banco anotado. O repositório principal `simolus3/drift` usa MIT, mantém gerador e runtime em versões compatíveis com as dependências já fixadas no FinaMind. O exemplo multiplataforma demonstra DAOs junto de tabela/consulta Drift e testes com SQLite em memória. Fontes: [documentação de DAOs](https://drift.simonbinder.eu/dart_api/daos/), [exemplo multiplataforma](https://github.com/simolus3/drift/tree/develop/examples/app), [licença MIT](https://github.com/simolus3/drift/blob/develop/LICENSE).

Escopo inicial: mover apenas `watchTransactions` e `upsertTransaction` para um DAO tipado sobre a tabela Drift `Transactions`; manter métodos de fachada em `AppDatabase` para preservar os chamadores existentes e evitar migração simultânea de providers, telas, sync, demo e testes. Não copiar código do exemplo, adicionar dependência, mudar schema ou alterar regras/centavos. O gerador Drift produz os bindings do DAO. Decisão: **adaptar o padrão oficial de DAO**, começando pequeno; outros métodos de renda, alocação, recibo e relatórios permanecem no banco até uma extração própria com testes focados.

Ao gerar o manager desse DAO, o Drift avisou que as duas referências de `Transactions` para `Accounts` geravam o mesmo nome reverso. A página oficial do Manager recomenda `@ReferenceName()` nesses casos e explica que o conflito é de nomes de filtros/orderings. Foram atribuídos `accountTransactions` e `transferDestinationTransactions`; a anotação só muda os nomes gerados para navegação, sem modificar as colunas ou o SQL persistido. Referência: [Drift Manager — Name Clashes](https://drift.simonbinder.eu/dart_api/manager/#name-clashes).
