# Pesquisa open source — FinaMind

Este documento registra pesquisas de soluções abertas para orientar a implementação do FinaMind. Antes de cada função nova, ampliação relevante ou dependência, procure alternativas equivalentes, registre evidências e decida se vale adotar, adaptar, usar só como referência ou rejeitar. Aprender com implementações existentes é desejável; importar código sem avaliação não é.

## Critérios obrigatórios

Para cada necessidade, registre:

1. **Problema e escopo**; pesquise o código e testes do FinaMind para evitar duplicação.
2. **Alternativas**: repositórios/documentação, revisão ou versão examinada e data. Prefira fontes primárias compatíveis com a stack atual.
3. **Qualidade verificável**: comportamento/contratos, atividade/releases, licença/avisos, dependências, testes/CI, vulnerabilidades conhecidas, tratamento de dados e segurança.
4. **Compatibilidade e custo**: Flutter/Dart, Riverpod, Drift/SQLite, Supabase e offline; tamanho, manutenção, migração, plataformas e operação.
5. **Decisão**: adotar pacote, adaptar padrão, usar como referência ou rejeitar; explique por quê e como validar por testes.

Não use estrelas, downloads ou texto promocional como prova de qualidade. Revise licença e origem antes de copiar; preserve avisos e atribuição exigidos. Inspecione código baixado antes de executá-lo. Se licença/procedência for incerta, implemente de forma independente. Uma pesquisa anterior só vale se necessidade, versão e compatibilidade continuarem iguais.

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
