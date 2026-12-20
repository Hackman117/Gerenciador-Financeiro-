# Estratégia de testes do FinaMind

Esta regra adapta o ciclo Red/Green e a prestação de contas dos projetos vizinhos à stack Flutter. O nível de cobertura atual ainda precisa de medição; não herdar números de outros repositórios.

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

- Inventário estático atual: 12 arquivos `*_test.dart`, cerca de 148 chamadas `test`/`testWidgets` (contagem textual, não resultado de execução).
- Os testes cobrem contas, transações, orçamento/metas/recorrência, cartões, autenticação, banco, dados demo, relatórios, dinheiro, botões e smoke de telas.
- Execução registrada em 19/12/2026: `flutter test --no-pub` — **155 testes passaram, 0 falhas**. `flutter analyze --no-pub` concluiu com **50 informações/avisos de depreciação** e nenhum erro de análise (retorno 1 por itens informativos).
- Flutter/Dart neste ambiente: Flutter **3.50.3 stable**, Dart **3.14.3**. O projeto declara `sdk: ^3.13.5`.
- Cobertura percentual/por linha/branches: **não medida**; `flutter test` não produz por si só relatório de cobertura.
- Próximo gate: `flutter test --coverage`, registrar o relatório e iniciar smoke real de Web/WASM e Android. Resolver falhas sem definir percentual obrigatório antes da linha de base.

## Pesquisa de soluções open source

Antes de implementar comportamento novo ou adicionar dependência, registre em docs/pesquisa-open-source.md o problema, alternativas examinadas, licença, atividade, segurança, testes, compatibilidade e decisão. Quando uma implementação externa inspirar um caso de teste, transforme o cenário em teste do domínio FinaMind; não trate os testes publicados pelo projeto externo como evidência de que nosso código funciona.
