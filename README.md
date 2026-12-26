# Triagem inteligente de tickets de suporte

[![testes](https://github.com/LucasVissotto/triagem-inteligente-tickets/actions/workflows/testes.yml/badge.svg)](https://github.com/LucasVissotto/triagem-inteligente-tickets/actions/workflows/testes.yml)

**CI:** GitHub Actions roda os testes do pré-filtro (`scripts/testes-prefiltro.js`) e valida os JSONs dos workflows a cada push/pull request na `main`.

> **English summary** — Hands-on AI automation project built with n8n and an LLM (OpenAI gpt-4o-mini): a support ticket comes in through a form, gets classified into structured JSON (category, priority, sentiment, likely cause, missing-information flag), is matched against a knowledge base, gets a draft reply written by a second LLM, and lands as a Trello card routed by priority for the analyst to review. The classifier was evaluated on a 10-ticket test set with ground truth across three prompt versions: priority accuracy went from 7/10 to 10/10 after turning each error into a calibration rule (for example, urgent tone without described impact is not critical priority). Full evaluation, prompts and the exported workflow are in this repository. Built by a B2B technical support analyst moving into applied AI and prompt engineering.

Projeto prático de automação com IA: um fluxo no n8n que recebe um ticket de suporte, classifica com LLM, consulta uma base de conhecimento, gera um rascunho de resposta e cria um card organizado no Trello para o analista revisar.

Construído a partir da minha experiência com suporte técnico B2B: a parte repetitiva da triagem (entender o tipo de problema, a urgência e o próximo passo) pode ser automatizada, mantendo o analista no controle da resposta final.

## Como funciona

1. **Entrada** — formulário com título e descrição do ticket.
2. **Classificação** — LLM (OpenAI gpt-4o-mini) com prompt estruturado devolve JSON com `categoria`, `prioridade`, `sentimento`, `causa_provavel` e `falta_informacao`.
3. **Base de conhecimento** — planilha (Google Sheets) com problema conhecido e solução padrão por categoria, consultada automaticamente a partir da classificação.
4. **Rascunho de resposta** — segundo LLM escreve a resposta ao cliente usando classificação + solução padrão, sem inventar prazo ou dado; se falta informação, pede os dados em vez de tentar resolver.
5. **Roteamento** — Switch por prioridade cria o card no Trello na lista correspondente (Critica, Alta, Media, Baixa), com classificação, solução padrão e rascunho na descrição.

![Fluxo no n8n](docs/fluxo-n8n.jpg)

![Quadro do Trello](docs/quadro-trello.jpg)

![Card gerado no Trello](docs/card-trello.jpg)

## Avaliação do classificador

O prompt foi avaliado com 10 tickets fictícios com gabarito, em três versões. Cada erro virou uma regra explícita de calibração e a mesma bateria foi reexecutada.

| Campo | v1 | v2 |
|---|---|---|
| Categoria | 9/10 | 10/10 |
| Prioridade | 7/10 | 10/10 |
| Sentimento | 8/10 | 5/10 |
| falta_informacao | 9/10 | 10/10 |
| Total | 33/40 | 35/40 |

Principais achados:

- Na v1, todos os erros de prioridade eram **para cima**: o modelo tratava tom urgente ("URGENTE!!!", sem problema descrito) como impacto. A regra "prioridade mede impacto e prazo, não o tom" corrigiu isso sem quebrar as críticas verdadeiras (operação parada, embarque no dia).
- A regra de sentimento da v2 apertou demais e empurrou casos frustrado/irritado para neutro. A v2.1 passou a considerar a situação (operação parada, prazo em risco, problema desde ontem) e recuperou a maior parte dos casos, sem regredir os outros campos.
- O rascunho chegou a inventar um caminho de menu que não estava na base de conhecimento. Ganhou uma regra anti-invenção: sem o passo a passo na base, ele diz que vai confirmar em vez de inventar.
- Mesmo ticket pode variar entre rodadas (ex.: `falta_informacao` true/false). Com modelo probabilístico, o correto é medir taxa de acerto e variação, não esperar perfeição.

## Stack

- n8n Community (local, via Docker)
- OpenAI API (gpt-4o-mini)
- Google Sheets como base de conhecimento
- Trello API para os cards

## Arquivos

- `workflow.json` — fluxo exportado do n8n (sem credenciais; para rodar, conecte suas próprias contas de OpenAI e Trello e aponte para a sua planilha)
- `avaliacao.md` — bateria de tickets, gabarito e resultados por versão do prompt
- `prompts.md` — prompts de classificação e de rascunho, com o histórico de calibração
- [`docs/resumo-completo.md`](docs/resumo-completo.md) — documentação técnica completa do projeto: arquitetura, cada nó do fluxo, códigos e prompts explicados, avaliações e evolução v1→v14, com prints

## Limitações e próximos passos

- Base de conhecimento simples, por categoria; o passo seguinte seria busca semântica (RAG) sobre artigos reais.
- Avaliação com 10 tickets fictícios; ampliar a bateria e rodar cada ticket mais de uma vez para medir variação.
- Entrada por formulário; em produção, viria de e-mail ou da ferramenta de chamados.
## Atualização v3 (23/12/2026) — pré-filtro determinístico

Entre o formulário e o classificador entrou um nó Code `PreFiltro` que extrai, por regras fixas e sem IA, sinais de **impacto** (alto/medio/baixo) e **prazo** (hoje/curto/sem_prazo), além de tom urgente e descrição curta. O prompt do classificador usa esses sinais separando impacto de prazo: **critica somente com impacto alto e prazo hoje**; impacto alto sem prazo hoje é alta; urgência só no tom, sem impacto descrito, não eleva a prioridade. Validado nos dois casos decisivos da bateria: documento com embarque hoje → critica; “URGENTE!!!” sem descrição → media.
## Log de execuções

Cada ticket classificado também é gravado em planilha Google Sheets via Apps Script (nó `LogPlanilha`, em paralelo com a criação do card e com Continue On Fail): data/hora, título, classificação e sinais do pré-filtro. Isso permite medir a taxa de acerto ao longo do tempo, não só na bateria de testes. No `workflow.json` publicado, a URL do Apps Script é um placeholder (`SEU_ID_DE_IMPLANTACAO`).
## Atualização v8 (23/12/2026) — confiança, lista Revisar e bateria de 30

- **Confiança**: o classificador devolve também `confianca` (0 a 1). Como o modelo se declara confiante demais em ticket vago, há teto determinístico: se falta informação ou a descrição é curta, confiança máxima de 0.5. Abaixo de 0.6, o card vai para a lista **Revisar** do Trello (primeira regra do Switch) em vez de entrar na fila de prioridade como certeza.
- **Entrada por webhook**: além do formulário, o fluxo aceita tickets via Webhook (o `PreFiltro` lê os dois formatos), o que permitiu automatizar a avaliação.
- **Bateria de 30 tickets**: script PowerShell (`scripts/rodar-bateria-30.ps1`) dispara 30 tickets com gabarito pelo webhook e o resultado é lido do log em planilha. Resultado: categoria 27/30, prioridade 26/30, sentimento 27/30, falta_informacao 29/30 — **109/120 campos (90,8%)**. Detalhes e erros em `avaliacao.md`.

![Fluxo v8 no n8n: formulário e webhook, PreFiltro, classificação, log e Switch com cinco saídas](docs/fluxo-n8n-v8.jpg)

*Fluxo v8: duas entradas (formulário e webhook), pré-filtro determinístico, log em planilha e Switch com a regra de confiança antes das prioridades.*

![Card de ticket vago na lista Revisar do Trello](docs/card-revisar.jpg)

*Ticket vago (“Não está funcionando direito aqui”) com confiança abaixo de 0.6: card cai na lista Revisar, com rascunho pedindo mais detalhes.*

![Script PowerShell disparando a bateria de 30 tickets](docs/bateria-powershell.jpg)

*Bateria automatizada: script PowerShell envia os 30 tickets um a um para o webhook.*

![Log em planilha com a classificação dos 30 tickets da bateria](docs/log-bateria-30.jpg)

*Log da bateria de 30: cada linha é um ticket classificado, com categoria, prioridade, sentimento e sinais do pré-filtro — é daqui que sai o placar de 109/120.*

## Atualização v9/v10 (24/12/2026) — log com confiança, fallback e deduplicação

- **Log com coluna `confianca`**: o `LogPlanilha` passou a gravar também a confiança da classificação, permitindo auditar quantos tickets caem na lista Revisar.
- **Fallback determinístico do LLM**: se o classificador (OpenAI) falhar, a saída de erro vai para o nó `FallbackClassificacao`, que classifica só pelos sinais do pré-filtro (impacto/prazo/tom), com `falta_informacao: true` e `confianca: 0.4` — ou seja, o ticket não some: cai na lista **Revisar** para um humano. O segundo LLM (rascunho) usa Continue On Fail: se falhar, o card sai sem rascunho em vez de quebrar o fluxo.
- **Deduplicação**: nó nativo **Remove Duplicates** entre o webhook e o `PreFiltro`, comparando o ticket com o histórico de execuções anteriores (`body.titulo`; na configuração inicial, `body.descricao`). Ticket repetido é barrado na porta, sem gastar chamada de LLM nem criar card duplicado. Para reavaliar a bateria de 30, é preciso desativar o nó ou limpar o histórico antes — senão a bateria inteira é barrada como duplicada (comportamento correto em produção).
- **Workflow único**: as cópias duplicadas criadas a cada importação do JSON foram arquivadas; ficou um workflow só, com webhook no path `triagem`.
- **Avaliação**: duas rodadas de correção de prompt sobre os erros da bateria de 30 levaram o placar de 109/120 (90,8%, v8) para **112/120 (93,3%)** na v9 e na v10. Detalhes em `avaliacao.md`.

![Fluxo com fallback determinístico do classificador](docs/fluxo-fallback.jpg)

*Fallback: a saída de erro do classificador desce para o FallbackClassificacao e volta para a validação — ticket classificado por regra, com confiança baixa, vai para revisão humana.*

![Execuções barradas pela deduplicação](docs/deduplicacao-execucoes.jpg)

*Deduplicação em ação: execuções de 12–15ms são tickets repetidos barrados na porta, sem chamada de LLM nem card duplicado.*

![Log da bateria v10 com coluna de confiança](docs/log-bateria-v10.jpg)

*Log da bateria v10, agora com a coluna de confiança ao lado da classificação e dos sinais do pré-filtro.*

## Atualização v11 (24/12/2026) — feedback, dashboard, RAG, dedup semântica, SLA e bateria de 50

- **Loop de feedback**: workflow separado `correcao-feedback` (`workflow-correcao-feedback.json`) com formulário para o analista registrar correções de classificação (campo, valor do modelo, valor correto, observação). As correções caem na aba `correcoes` da planilha de log, via o mesmo Apps Script — é a matéria-prima para a próxima rodada de calibração do prompt, com erro real em vez de só bateria sintética.
- **Dashboard**: aba `dashboard` na planilha de log com total de tickets, confiança média, % para revisão, % com falta de informação, correções registradas e contagens por categoria, prioridade e sentimento. Na publicação da v11: **326 tickets logados, confiança média 0,78, 24,8% para revisão, 20,2% com falta de informação**.
- **RAG na base de conhecimento**: em vez de uma solução padrão por categoria, o ticket e os itens da base são vetorizados com embeddings (`text-embedding-3-small`) e os **3 trechos mais relevantes** (similaridade de cosseno) vão para o prompt do rascunho, com a similaridade registrada no card. Se a chamada de embeddings falhar, cai para a busca antiga por categoria — o ticket nunca fica sem rascunho por causa do RAG.
- **Deduplicação semântica**: o embedding do ticket novo é comparado com os últimos 100 tickets (memória do workflow). Similaridade ≥ **0,80** marca possível duplicado: o card nasce na lista **Revisar**, com o título do ticket parecido e a similaridade — nunca descartado em silêncio, diferente do Remove Duplicates de texto igual. Validado com paráfrase de DUIMP rejeitada: similaridade 0,87, card marcado para revisão. (O limiar inicial de 0,92 não disparava em paráfrase; 0,80 foi calibrado no teste.)
- **SLA e roteamento**: cada card agora traz a **equipe responsável** (por categoria) e o **SLA de primeira resposta** (critica 1h, alta 4h, media 24h, baixa 72h) com o prazo calculado.
- **Fallback validado**: em 24/12/2026 o fallback do LLM foi testado de verdade — modelo trocado por um nome inválido, ticket enviado pelo webhook, card criado na lista Revisar com confiança 0,4 e causa "classificação por regra (LLM indisponível)". Nenhum ticket perdido com a IA fora.
- **Bateria de 50 tickets**: 30 originais + 20 novos de Comércio Exterior, com gabarito prévio (`scripts/rodar-bateria-50.ps1`). Prompt v10: **181/200 campos (90,5%)**; após corrigir os padrões de erro novos, prompt v11: **194/200 (97%)** — categoria 50/50, prioridade 46/50, sentimento 48/50, falta_informacao 50/50. Detalhes em `avaliacao.md`.
- **Infra**: `docker-compose.yml` para subir o n8n sem o comando gigante, reaproveitando o volume `n8n_data`. Versão em inglês completa em `README.en.md`.

Série de resultados: 33/40 → 35/40 (10 tickets) · 109/120 (90,8%) → 112/120 (93,3%) → 112/120 (93,3%) (30 tickets) · 181/200 (90,5%) → **194/200 (97%)** (50 tickets).

![Dashboard da triagem na planilha de log](docs/dashboard-v11.jpg)

*Dashboard v11: 326 tickets, confiança média 0,78, 24,8% para revisão, contagens por categoria, prioridade e sentimento.*

![Card gerado pelo fallback determinístico](docs/card-fallback-v11.jpg)

*Fallback validado: com o LLM indisponível, o card nasce na Revisar com confiança 0,4, equipe de triagem e SLA — nenhum ticket perdido.*

![Card de possível duplicado semântico](docs/card-duplicado-semantico.jpg)

*Dedup semântica: ticket parecido com um anterior vai para a Revisar marcado como possível duplicado, com a similaridade — nunca descartado em silêncio.*

![Log da bateria de 50 tickets, parte 1](docs/log-bateria-50-v11-1.jpg)

![Log da bateria de 50 tickets, parte 2](docs/log-bateria-50-v11-2.jpg)

*Log da bateria de 50 com o prompt v11: 194/200 campos (97%).*

## Atualização v12 (25/12/2026) — trilha da decisão, avaliação do rascunho, base maior e custo/latência

- **Trilha da decisão no card**: cada card agora registra qual regra decidiu cada parte, para auditoria — sinais do pré-filtro determinístico (impacto, prazo, tom urgente, descrição curta), classificação por LLM ou fallback, teto de confiança aplicado, duplicado semântico com similaridade, trecho principal do RAG e por que o card foi para aquela lista. Sugestão de um colega no post do projeto, implementada na v12.
- **SLA em horário de Brasília**: o prazo de primeira resposta no card agora sai formatado em `America/Sao_Paulo`, em vez de UTC.
- **Avaliação determinística do rascunho**: novo nó `AvaliaRascunho` entre o `ResumoFinal` e o Switch/log, com 4 checagens sem IA — o rascunho usa a solução da base, pede informação quando falta, não inventa caminho de menu nem prazo de resolução, e mantém tom profissional. Score de 0 a 4 no card e no log; a média aparece no dashboard.
- **Base de conhecimento ampliada**: de 8 para **24 itens** (2 novos por categoria, com casos de Comércio Exterior: DUIMP rejeitada, certificado vencido, integração Siscomex, divergência de imposto). No caso de teste DUIMP rejeitada, a similaridade do trecho principal subiu de ~0,4 para **0,75** — o trecho certo, não só o da categoria certa.
- **Custo e latência por ticket**: duração e custo estimado (tokens aproximados × preço do gpt-4o-mini) gravados no log via Apps Script (`apps-script.gs`, agora versionado no repo) e resumidos no dashboard. Na bateria de 50 tickets reexecutada na v12 (25/12/2026): **classificação 193/200 campos (96,5%), score médio do rascunho 3,9/4, duração média ~5,7s, custo ~US$ 0,00029/ticket** — detalhe em `avaliacao.md`. Dashboard na publicação da v12: **328 tickets, confiança média 0,77, 25,3% para revisão, 20,4% com falta de informação**.

![Card v12 com score do rascunho e SLA em Brasília](docs/card-trilha-decisao-1.jpg)

![Trilha da decisão no card](docs/card-trilha-decisao-2.jpg)

*Trilha da decisão: pré-filtro, LLM, duplicado semântico a 0,85, trecho RAG a 0,75 e destino Revisar — cada regra registrada para auditoria.*

![Fluxo n8n v12 completo](docs/fluxo-n8n-v12.jpg)

*Fluxo v12: formulário/webhook → dedup → pré-filtro → LLM com fallback → RAG → rascunho → avaliação do rascunho → cards por prioridade + log.*

![Dashboard v12 com score, duração e custo](docs/dashboard-v12.jpg)

*Dashboard v12: 328 tickets, confiança média 0,77, score médio do rascunho 4/4, 8,7s e US$ 0,00029 por ticket.*

## Atualização v13 (25/12/2026) — prompt v12, formulário, alerta de SLA e testes

- **Prompt de classificação v12**: regras derivadas dos erros da bateria anterior (usuário bloqueado sem prazo = media; DUIMP rejeitada/Portal Único fora = critica; tela em branco = media; sentimento frustrado em consulta demorando, erro ao salvar e embarque amanhã). Bateria de 50 reexecutada: **196/200 campos (98%)**, score médio do rascunho 3,9/4 — melhor placar da série. Detalhes em `avaliacao.md`, prompt em `prompts.md`.
- **Formulário como entrada**: Form Trigger ligado ao mesmo fluxo do webhook (título + descrição), validado com ticket real gerando card critica com trilha da decisão.
- **Alerta de SLA** (`workflow-alerta-sla.json`): schedule de hora em hora lista os cards da lista Critica, filtra os parados há mais de 1h (SLA de primeira resposta) e comenta no card avisando o estouro.
- **Testes do pré-filtro** (`scripts/testes-prefiltro.js`): casos fixos da lógica determinística de sinais, rodáveis fora do n8n com `node scripts/testes-prefiltro.js`.

![Card gerado a partir do formulário](docs/card-formulario-v13.jpg)

## Atualização v14 (25/12/2026) — entrada por e-mail, anexo, métricas por equipe e alerta de SLA validado

- **Entrada por e-mail (IMAP)**: terceira entrada do fluxo, junto com formulário e webhook. Assunto vira título, corpo vira descrição; o pré-filtro lê `subject`/`text` além dos campos do formulário. Validado com e-mail real gerando card critica com trilha da decisão e score 4/4.
- **Anexo no formulário**: campo de arquivo opcional; o nome do anexo é registrado no card (o binário não atravessa os nós Code do fluxo, então o registro é o nome do arquivo).
- **Prompt de classificação v13**: regras dos erros restantes da bateria anterior. Bateria de 50: **195/200 campos (97,5%)**, score do rascunho 3,9/4. Série: 194 → 193 → 196 → 195, patamar estável em ~97–98% (detalhe em `avaliacao.md`).
- **Métricas por equipe e correções no dashboard**: volume por equipe responsável (via categoria) e correções do analista por campo — o loop de feedback mostrando qual campo o modelo mais erra.
- **Alerta de SLA validado**: o workflow `alerta-sla` comentou automaticamente no card critica parado há mais de 1h, sem intervenção manual.

![Card gerado a partir de e-mail](docs/card-email-v14.jpg)

![Quadro com comentário automático de alerta de SLA](docs/quadro-alerta-sla-v14.jpg)
