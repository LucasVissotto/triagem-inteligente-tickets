# Triagem inteligente de tickets de suporte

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

