# Triagem inteligente de tickets de suporte — resumo completo e técnico

**Projeto pessoal de Lucas Vissotto de Carvalho · 21 a 25 de dezembro de 2026 · da v1 à v14**
Repositório público: https://github.com/LucasVissotto/triagem-inteligente-tickets

> Este documento resume tudo o que foi construído, como cada parte funciona por dentro (código, prompts, regras e limiares), como o sistema foi avaliado e como evoluiu versão a versão. É um projeto pessoal de estudo e portfólio, rodando localmente; não é um sistema em produção corporativa.

---

## 1. Objetivo e ideia central

Automatizar a parte repetitiva da triagem de tickets de suporte técnico B2B — entender o tipo de problema, a urgência real, a equipe responsável e o próximo passo — **mantendo o analista humano no controle da resposta final**. Nada é enviado ao cliente automaticamente: o sistema classifica, organiza e prepara um rascunho; quem decide e envia é a pessoa.

A tese técnica do projeto, repetida em todas as versões, é **combinar IA com regras determinísticas**:

- O **LLM** faz o que é interpretação de linguagem (categoria, causa provável, sentimento, rascunho).
- O **código determinístico** faz o que precisa ser garantido (sinais de impacto/prazo, teto de confiança, roteamento para revisão, fallback, deduplicação, avaliação do rascunho, trilha de auditoria).
- **Confiança baixa não vira certeza**: ticket vago, duplicado ou classificado sem LLM vai para uma lista **Revisar**, em vez de entrar na fila como se estivesse certo.
- **Cada erro de avaliação vira uma regra explícita** no prompt ou no código, e a mesma bateria de testes é reexecutada para medir o efeito.

Contexto: construído a partir da experiência do autor com suporte B2B, PL/SQL e sistemas de Comércio Exterior (DUIMP, Portal Único Siscomex, NF-e, certificado digital) — por isso vários casos de teste e itens da base de conhecimento são desse domínio.

## 2. Arquitetura geral

**Stack**

| Peça | Tecnologia | Papel |
|---|---|---|
| Orquestração | n8n Community local (Docker, `localhost:5678`) | Os três workflows |
| Classificação e rascunho | OpenAI `gpt-4o-mini` (dois nós LLM separados) | JSON estruturado + texto de resposta |
| Busca semântica | OpenAI `text-embedding-3-small` | RAG na base + deduplicação semântica |
| Base de conhecimento | Google Sheets (24 itens, export CSV) | Problema conhecido → solução padrão |
| Log, correções e dashboard | Google Sheets + Apps Script (`doPost`) | Auditoria, feedback e métricas |
| Fila de trabalho | Trello (5 listas) | Cards por prioridade + Revisar |
| Versionamento e CI | GitHub + GitHub Actions | Repo público, testes a cada push |

**Os três workflows**

1. **`triagem-tickets`** — o fluxo principal (24 nós na v14).
2. **`correcao-feedback`** — formulário onde o analista registra correções da classificação (loop de feedback).
3. **`alerta-sla`** — de hora em hora, comenta nos cards críticos parados há mais de 1h.

**Fluxo principal, em uma linha:**

Entradas (formulário / webhook / e-mail IMAP) → Remove Duplicates → **PreFiltro** (sinais + redação de dados sensíveis) → **LLM de classificação** (ou **fallback** determinístico se o LLM falhar) → **Classificacao** (validação de enums + teto de confiança + sentimento por regra) → **BaseConhecimento** (baixa a base em CSV) → **Embeddings** → **BuscaSemantica** (RAG top-3 + deduplicação semântica) → **RascunhoResposta** (2º LLM) → **ResumoFinal** (equipe, SLA, trilha da decisão) → **AvaliaRascunho** (score 0–4, custo e latência) → **Switch** (Revisar se confiança < 0,6; senão lista da prioridade) → **card no Trello** + **LogPlanilha** em paralelo.

![Fluxo completo no n8n (v12)](fluxo-n8n-v12.jpg)
*O workflow principal no editor do n8n.*

![Quadro do Trello](quadro-trello.jpg)
*O quadro com as listas por prioridade.*

## 3. Entradas (três portas, um formato interno)

### 3.1 Formulário (Form Trigger) — desde a v1
Nó `On form submission`, título "Triagem de tickets". Campos: `titulo` (obrigatório), `descricao` (textarea, obrigatório) e, desde a v14, `anexo` (arquivo, opcional). É a entrada "humana" de demonstração. Validado em 25/12/2026 pela Production URL gerando card critica com trilha e score 4/4.

![Card gerado a partir do formulário](card-formulario-v13.jpg)

### 3.2 Webhook — desde a v8
Nó `Webhook`, `POST /webhook/triagem`. Recebe JSON com `titulo`/`descricao` dentro de `body`. Foi criado para **automatizar a avaliação**: scripts PowerShell (`scripts/rodar-bateria-30.ps1`, `rodar-bateria-50.ps1`) disparam dezenas de tickets com gabarito contra o fluxo real, sem clicar em formulário.

### 3.3 E-mail (IMAP) — v14
Nó `Email Trigger (IMAP)` escutando uma caixa Gmail (`imap.gmail.com:993`, senha de app com verificação em duas etapas). O **assunto vira o título** e o **corpo vira a descrição** — o PreFiltro lê `subject`/`text`/`textPlain` além dos campos do formulário. Validado em 25/12/2026 com e-mail real gerando card critica, trilha completa e score 4/4. É a entrada mais próxima de como suporte de verdade recebe chamado.

![Card gerado a partir de e-mail](card-email-v14.jpg)

### 3.4 Anexo no formulário — v14 (e seu limite honesto)
O campo de arquivo chega como binário (`$binary.anexo.fileName`). O binário **não atravessa os nós Code** do meio do fluxo, então subir o arquivo para o card exigiria reestruturar o workflow. A solução adotada: o PreFiltro captura o **nome do anexo** (`anexo_nome`) e o card registra `**Anexo:** nome-do-arquivo` (ou "nenhum"). Limite documentado no README, não escondido.

### 3.5 Remove Duplicates (deduplicação exata)
Nó nativo do n8n logo após as entradas, operação `removeItemsSeenInPreviousExecutions`, chave `body.titulo`: se o mesmo título já foi processado em execução anterior, o item é descartado antes de gastar LLM. O histórico é do próprio nó — por isso, para rodar as baterias de avaliação (que repetem os mesmos tickets), o nó é **desativado durante a bateria e reativado depois**. Exige workflow publicado (execução de produção) para a memória persistir.

![Execuções com deduplicação](deduplicacao-execucoes.jpg)

## 4. PreFiltro — sinais determinísticos e privacidade

Arquivo: `prefiltro-v13.js` (nó Code). É a primeira coisa que o ticket encontra, **antes de qualquer IA**. Faz quatro coisas:

**4.1 Normaliza as três entradas** num formato único: `titulo`/`descricao` do formulário, `body.titulo`/`body.descricao` do webhook, `subject`/`text` do e-mail.

**4.2 Extrai sinais por regex** sobre título+descrição em minúsculas:

| Sinal | Valores | Como decide (exemplos de padrões) |
|---|---|---|
| `impacto` | alto / medio / baixo | alto: "operação parada", "parou", "ninguém consegue", "todos", "não transmite", "bloqueado", "sem acesso"; medio: "erro", "falha", "lento", "não consigo", "divergente" |
| `prazo` | hoje / curto / sem_prazo | hoje: "hoje", "agora", "embarque", horário; curto: "amanhã", "reunião", "segunda", "prazo" |
| `tom_urgente` | true/false | "urgente", "!!!", "ajuda agora" |
| `descricao_curta` | true/false | descrição com menos de 40 caracteres |

A ideia: separar **impacto e prazo** (o que define prioridade de verdade) do **tom** (caixa alta e exclamação não são urgência). Esses sinais vão junto no prompt do LLM e também alimentam o fallback e o teto de confiança.

**4.3 Redige dados sensíveis** (`limpar()`): e-mails viram `[email]`, CPF `[cpf]`, CNPJ `[cnpj]`, telefone `[telefone]` — **antes** de o texto ir para o LLM, para o card ou para o log. Privacidade por construção, não por promessa.

**4.4 Carimba o início** (`inicio_ms = Date.now()`) para medir latência de ponta a ponta, e captura o nome do anexo.

Saída: `{ titulo, descricao, inicio_ms, anexo_nome, sinais: { impacto, prazo, tom_urgente, descricao_curta } }` — tudo já limpo.

## 5. LLM de classificação + prompt v13

Nó `Basic LLM Chain` com modelo `gpt-4o-mini`. O prompt (`prompt-classificacao-v13.txt`, versionado em `prompts.md`) exige **somente JSON válido**, sem markdown:

```json
{"categoria": "...", "prioridade": "...", "sentimento": "...",
 "causa_provavel": "...", "falta_informacao": true/false, "confianca": 0.0}
```

**Enums fechados**

- **Categoria** (8): `acesso_login`, `erro_sistema`, `duvida_uso`, `integracao_api`, `performance`, `dados_relatorio`, `solicitacao_acesso`, `outro`.
- **Prioridade** (4): `baixa`, `media`, `alta`, `critica` — critica = operação parada ou prazo legal/embarque em risco **hoje**; alta = função importante indisponível sem contorno; media = problema com contorno ou dúvida que bloqueia tarefa; baixa = dúvida geral/pedido sem urgência.
- **Sentimento** (3): `neutro`, `frustrado`, `irritado`.
- `causa_provavel`: uma frase curta, sem inventar dado que não está no ticket.
- `falta_informacao`: true se não dá para agir sem perguntar algo ao cliente.
- `confianca`: 0 a 1; ticket vago/ambíguo deve ficar abaixo de 0,6 (mas a garantia real é determinística, ver seção 6).

**Regras de calibração** — o coração do prompt, todas nascidas de erros reais nas baterias. Exemplos:

- Prioridade mede **impacto e prazo, não o tom**: "URGENTE!!!" sem problema descrito não eleva prioridade; vira media + `falta_informacao` true.
- Acesso de um único usuário / tela em branco de um usuário, sem operação parada e sem prazo hoje: **media**, não alta.
- Erro 500 ao exportar relatório é `erro_sistema`; `dados_relatorio` é divergência de valores ou relatório vazio. Relatório vazio sem período: media, neutro, falta informação.
- Lentidão de API/webservice é `integracao_api`; `performance` é tela/consulta do usuário final (inclusive tela de DUIMP demorando — nunca `dados_relatorio`). Tela em branco é `erro_sistema`, não performance.
- Sistema fora do ar para vários usuários é `erro_sistema`, não `acesso_login`; certificado digital vencido que impede assinar é `acesso_login`.
- DUIMP/documento de Comércio Exterior rejeitado é `erro_sistema`; NCM divergente com navio amanhã é **alta** (critica é prazo hoje); canal vermelho com liberação hoje é alta, salvo operação parada; drawback/ato concessório vencendo sem prorrogar é `erro_sistema`.
- Pergunta de "onde fica/como usa" é `duvida_uso`; sugestão de melhoria é `outro`; cadastro de usuário novo é `solicitacao_acesso`.
- Sentimento **frustrado** também para relato factual com impacto: operação parada, prazo hoje/amanhã em risco, problema desde ontem, usuário bloqueado, lentidão que atrapalha, vencimento próximo. **Irritado** só para cobrança agressiva/caixa alta/urgência sem descrição.

**Bloco de sinais**: o prompt recebe os sinais do PreFiltro e instruções de uso — critica **somente** com impacto alto **E** prazo hoje; prazo sem impacto alto no máximo alta; tom urgente com impacto baixo é ignorado; se os sinais conflitarem com o texto, confiar no texto.

## 6. Nó Classificacao — validação e garantias determinísticas

Nó Code que recebe o texto bruto do LLM e **não confia nele**:

1. **Extrai o JSON** entre o primeiro `{` e o último `}` (tolera texto em volta); se o parse falhar, usa objeto vazio e cai nos padrões seguros.
2. **Valida os enums**: categoria fora da lista → `outro`; prioridade inválida → `media`; sentimento inválido → `neutro`; `falta_informacao` não-booleano → `true` (na dúvida, falta informação); causa ausente → "não identificada".
3. **Teto de confiança**: a confiança declarada pelo modelo só vale se for número entre 0 e 1 (senão 0,5); se `falta_informacao` ou `descricao_curta`, a confiança é **limitada a 0,5** — independente do que o modelo declarou. Motivo medido: o modelo se declarava 0,7–0,9 confiante em ticket vago ("Não está funcionando direito aqui").
4. **Sentimento por regra**: `tom_urgente` + impacto baixo ⇒ `irritado`, sobrescrevendo o modelo (foi o ajuste v2.1 que recuperou o sentimento sem regredir os outros campos).

## 7. Fallback determinístico (quando o LLM falha)

O nó do LLM tem saída de erro ligada (`On Error: Continue` com error output) para o nó `FallbackClassificacao`. Se a API falhar (validado em 24/12/2026 forçando modelo inválido):

- Prioridade só pelos sinais: impacto alto + prazo hoje → `critica`; impacto alto → `alta`; impacto baixo + sem prazo → `baixa`; resto → `media`.
- Categoria `outro`, causa "classificação por regra (LLM indisponível)", `falta_informacao` true, **confiança fixa 0,4** — ou seja, sempre cai na lista **Revisar**.
- O resultado é devolvido no mesmo formato (`text` com JSON), então o restante do fluxo não muda.

O ticket **nunca some** porque a IA caiu: ele entra classificado por regra e marcado para revisão humana.

![Fluxo com fallback](fluxo-fallback.jpg)
![Card gerado pelo fallback](card-fallback-v11.jpg)

## 8. Base de conhecimento

Planilha Google Sheets com colunas `categoria | problema | solucao`. Começou com 8 itens (um por categoria) e cresceu na v12 para **24 itens** (2 novos por categoria, casos de Comércio Exterior: DUIMP rejeitada, certificado vencido, NCM divergente, documento que não transmite etc.).

O nó `HTTP Request` baixa a planilha como CSV (export público da planilha) e o nó `BaseConhecimento` faz o **parse do CSV em código** (parser próprio, com tratamento de aspas e vírgulas dentro de campos), filtra linhas vazias e devolve a base inteira em `itens_base`, junto com a classificação e o ticket limpo. Devolver a base inteira (em vez de só a linha da categoria) é o que permite a busca semântica da etapa seguinte.

Efeito medido da base maior: no caso DUIMP, a similaridade do trecho principal subiu de ~0,4 para **0,75**.

## 9. Embeddings + BuscaSemantica — RAG e deduplicação semântica

Arquivo: `busca-semantica-v11.js`.

**Nó Embeddings** (HTTP POST para a API da OpenAI, modelo `text-embedding-3-small`, credencial existente, `On Error: Continue` com saídas de sucesso **e** erro ligadas na BuscaSemantica): manda num único request o ticket (`titulo. descricao`) seguido de todos os itens da base (`categoria: problema — solucao`). A resposta traz um vetor por texto: `data[0]` é o ticket, `data[1..]` são os itens.

**BuscaSemantica** faz duas coisas com esses vetores, usando **similaridade de cosseno** implementada em código puro:

1. **RAG (recuperação para o rascunho)**: calcula a similaridade do ticket com cada item da base, ordena e fica com o **top-3** (`trechos_base`, com similaridade arredondada em 2 casas). O trecho principal vira `problema_conhecido`/`solucao_padrao`. Antes da v11, a busca era só "a linha da categoria"; com embeddings, o trecho recuperado é o semanticamente mais parecido com o problema descrito.
2. **Deduplicação semântica**: compara o vetor do ticket com os **últimos 100 tickets** guardados na memória do workflow (`$getWorkflowStaticData('global')`). Se a maior similaridade for **≥ 0,80**, marca `possivel_duplicado` com o título do ticket parecido e a similaridade. Duplicado **não é descartado**: a confiança é limitada a 0,5 no ResumoFinal e o card vai para Revisar marcado como possível duplicado. Validado em 24/12/2026 com similaridade 0,87; na bateria da v13, foi ele que mandou 46 cards para Revisar (tickets repetidos da bateria anterior) — comportamento esperado. A memória só persiste em execução de produção com o workflow publicado.

**Fallback sem embeddings**: se a API falhar ou o número de vetores não bater (`itens_base.length + 1`), volta ao comportamento antigo — item da mesma categoria, similaridade `null`. O fluxo degrada, não quebra.

![Card de duplicado semântico](card-duplicado-semantico.jpg)

## 10. RascunhoResposta — o segundo LLM

Nó `RascunhoResposta` (`gpt-4o-mini`), prompt próprio (v11, com trechos do RAG). Regras:

- Português brasileiro, tom cordial e profissional, **máximo 120 palavras**.
- Usar **somente** as informações fornecidas: não inventar prazo, nome, link, número de chamado, caminho de menu, tela, botão ou passo a passo que não esteja nos trechos da base. Se o trecho menciona um passo sem detalhar, dizer que vai confirmar o caminho exato e retornar.
- Usar os trechos da base **só se forem pertinentes**; se nenhum ajudar, não forçar — pedir as informações que faltam ou dizer que está em análise.
- Se `falta_informacao` for true: **não tentar resolver**, pedir especificamente os dados que faltam.
- Se prioridade critica: reconhecer a urgência na primeira frase.
- Terminar oferecendo ajuda adicional, sem assinatura com nome próprio; devolver só o texto da resposta.

A regra anti-invenção nasceu de um erro real da v1: o rascunho inventou um caminho de menu que não existia na base.

## 11. ResumoFinal — equipe, SLA e trilha da decisão

Arquivo: `resumo-final-v13.js`. Junta classificação + busca + rascunho e adiciona a camada operacional:

**Equipe responsável por categoria** (roteamento organizacional):

| Categoria | Equipe |
|---|---|
| acesso_login, solicitacao_acesso | Suporte N1 — Acesso |
| duvida_uso | Suporte N1 — Dúvidas |
| erro_sistema, performance | Sustentação — Sistemas |
| integracao_api | Sustentação — Integrações |
| dados_relatorio | Sustentação — Dados e Relatórios |
| outro | Triagem — Revisar destino |

**SLA de primeira resposta por prioridade**: critica **1h**, alta **4h**, media **24h**, baixa **72h**. O prazo absoluto (`prazo_sla`) é formatado em pt-BR no fuso **America/Sao_Paulo** (antes saía em UTC com "Z" — corrigido na v12).

**Confiança final**: se `possivel_duplicado`, teto de 0,5 (somando-se ao teto por falta de informação/descrição curta aplicado na Classificacao).

**Trilha da decisão** (v12, sugestão de um colega no LinkedIn — ver seção 17): lista de frases que registram **qual regra decidiu cada parte**, para auditoria. Exemplo do que ela contém:

- `Pré-filtro: impacto alto, prazo hoje, tom_urgente false, descricao_curta false`
- `Classificação: LLM (gpt-4o-mini), confiança declarada 0.9` — ou `regra determinística (fallback, LLM indisponível)`
- `Teto de confiança 0,5 aplicado: falta_informacao ou descrição curta`
- `Duplicado semântico: similaridade 0.87 com "..." (limiar 0,80) → confiança limitada a 0,5`
- `RAG: trecho principal "..." (similaridade 0.75)` — ou `Base: fallback por categoria (embeddings indisponíveis)`
- `Destino: lista Revisar (confiança 0.5 < 0,6)` ou `Destino: lista critica (confiança 0.9)`

![Card com trilha da decisão (1)](card-trilha-decisao-1.jpg)
![Card com trilha da decisão (2)](card-trilha-decisao-2.jpg)

## 12. AvaliaRascunho — score determinístico, custo e latência

Arquivo: `avalia-rascunho-v12.js`. Antes de o card nascer, o rascunho passa por **4 checagens determinísticas** (sem outro LLM julgando):

1. **`usa_base`** — o rascunho usa pelo menos **2 palavras-chave** (mais de 4 letras, sem acento) da solução do trecho principal da base.
2. **`pede_info_quando_falta`** — se falta informação, o texto precisa pedir dados ("informe", "envie", "poderia", "precisamos", "qual"...); se não falta, passa automaticamente.
3. **`sem_invenccao`** — reprova se aparecer caminho de menu inventado (`menu X >`, `configurações >`) ou promessa de prazo ("em até N horas/dias", "resolvido em").
4. **`tom_profissional`** — precisa de saudação/agradecimento ("olá", "prezado", "agradecemos", "entendemos", "recebemos"...).

Score 0–4 vai para o card e para o log. Nas baterias de 50, a média ficou em **3,9/4**.

**Custo e latência por ticket**: duração = agora − `inicio_ms` do PreFiltro (média ~**5,7s**); custo estimado por tamanho de texto (~4 caracteres/token, +4.500 caracteres de prompt de entrada, +80 tokens de saída) aos preços do `gpt-4o-mini` (US$ 0,15/1M tokens de entrada, US$ 0,60/1M de saída) — média ~**US$ 0,00029 por ticket**. É estimativa declarada como estimativa, não fatura.

## 13. Switch, cards do Trello e LogPlanilha

**Switch** (5 saídas, nesta ordem — a ordem importa):

1. `confianca < 0,6` → lista **Revisar**, título `[revisar] título do ticket`;
2. prioridade `critica` → lista Critica;
3. `alta` → Alta; 4. `media` → Media; 5. `baixa` → Baixa.

Ou seja: **incerteza ganha da prioridade**. Um ticket critica com confiança 0,5 não entra na fila crítica como certeza — vai para revisão humana marcado.

**Card** (template `descricao-card-v13.txt`, igual nas 5 listas): descrição do cliente (já redigida), categoria, prioridade, sentimento, causa provável, falta informação, confiança, equipe responsável, SLA com prazo em horário de Brasília, possível duplicado (se houver), score do rascunho, **trilha da decisão**, trechos da base usados com similaridade, o **rascunho de resposta** com o aviso "revisar antes de enviar" e o nome do anexo.

![Card gerado no Trello](card-trello.jpg)
![Card na lista Revisar](card-revisar.jpg)

**LogPlanilha**: em paralelo ao card, POST JSON para um Apps Script (URL fora do repositório público; no repo vai o placeholder) com título, categoria, prioridade, sentimento, falta_informacao, confiança, sinais do pré-filtro (impacto/prazo/tom_urgente), score do rascunho, duração e custo. É esse log que alimenta o dashboard e a conferência das baterias.

## 14. Workflows auxiliares

### 14.1 correcao-feedback — loop de feedback humano
Formulário com: título do ticket, **campo corrigido** (dropdown: categoria/prioridade/sentimento/falta_informacao), valor do modelo, valor correto e observação. O nó `LogCorrecao` faz POST com `tipo: "correcao"` para o mesmo Apps Script, que grava na aba `correcoes`. Testado em 24/12/2026 (`ok: true, destino: correcoes`). É a matéria-prima para saber **qual campo o modelo mais erra na prática** — e transformar erro recorrente em regra nova de prompt.

### 14.2 alerta-sla — vigilância de SLA
Quatro nós: **Schedule Trigger** de hora em hora → **HTTP GET** na API do Trello listando os cards da lista Critica (credencial Trello existente) → **FiltraSlaEstourado** (`filtra-sla-estourado.js`: filtra cards cuja última atividade foi há mais de **1h** — o SLA de critica — e calcula `horas_parado` com uma casa decimal) → **HTTP POST** comentando no próprio card: *"Alerta SLA: card critica parado há Xh (SLA de primeira resposta: 1h)"*.

Validado de ponta a ponta na v14: o comentário apareceu sozinho no card parado, sem intervenção manual. Detalhe operacional aprendido no caminho: com o n8n local fechado, nada roda — nem alerta, nem formulário, nem webhook (os dados persistem no volume do Docker).

![Quadro com comentário automático de alerta de SLA](quadro-alerta-sla-v14.jpg)

## 15. Apps Script, log e dashboard

Arquivo: `apps-script-v12.js` (versionado no repo como `apps-script.gs`). Um único `doPost` atende dois payloads:

- **`tipo: "correcao"`** → aba `correcoes` (cria a aba com cabeçalho se não existir): data, título, campo corrigido, valor do modelo, valor correto, observação.
- **Log padrão** (sem `tipo`, compatível com o LogPlanilha) → aba de log, colunas: **A** data/hora, **B** título, **C** categoria, **D** prioridade, **E** sentimento, **F** falta_informacao, **G** confiança, **H** impacto, **I** prazo, **J** tom_urgente, **K** score_rascunho, **L** duracao_ms, **M** custo_usd_estimado (K–M entraram na v12). Tipos são defendidos na gravação (confiança não-numérica vira 0,5, booleanos coagidos).

**Dashboard** (aba na mesma planilha, fórmulas pt-BR com `;`): total de tickets, confiança média, % enviado para revisão, % com falta de informação, distribuição por categoria/prioridade, score médio do rascunho, duração média, custo médio — e, desde a v14, **volume por equipe responsável** (via categoria) e **correções por campo** (o feedback mostrando onde o modelo erra). Números de referência durante a v12: 328 tickets, confiança média 0,77, 25,3% para revisão, 20,4% com falta de informação.

![Dashboard (v11)](dashboard-v11.jpg)
![Dashboard (v12)](dashboard-v12.jpg)

## 16. Testes automatizados e CI

`scripts/testes-prefiltro.js`: 5 casos que extraem a lógica de sinais do PreFiltro e validam fora do n8n com `node testes-prefiltro.js` (sistema fora do ar → impacto alto/prazo hoje; senha expirada → baixo/sem prazo; DUIMP com desembaraço amanhã → prazo curto; lentidão de setor → medio; "oi" → descrição curta). O script sai com código de erro se algum caso falhar — sem isso, o CI passaria mesmo com FAIL.

**CI (GitHub Actions)**, arquivo `.github/workflows/testes.yml`: a cada push/pull request na `main`, sobe Node 20, roda os testes do pré-filtro e **valida que os três JSONs de workflow são JSON válido**. Badge de status no topo dos READMEs (PT e EN). O arquivo de workflow precisou ser criado pela interface web do GitHub (o conector usado nas publicações não tem permissão de workflows) — registrado aqui porque faz parte da história real do projeto.

## 17. Avaliação — como a qualidade foi medida

Método fixo desde o primeiro dia: **bateria de tickets fictícios com gabarito** (categoria, prioridade, sentimento e falta_informacao esperados = 4 campos por ticket), execução contra o fluxo real, conferência campo a campo no log, e cada erro virando regra explícita antes da rodada seguinte. Placar sempre em campos acertados, nunca "parece bom".

### 17.1 Bateria de 10 (21/12/2026) — nascimento do método
| Campo | Prompt v1 | Prompt v2 |
|---|---|---|
| Categoria | 9/10 | 10/10 |
| Prioridade | 7/10 | 10/10 |
| Sentimento | 8/10 | 5/10 |
| falta_informacao | 9/10 | 10/10 |
| **Total** | **33/40** | **35/40** |

Achados que definiram o projeto: na v1, **todos os erros de prioridade eram para cima** — tom urgente era lido como impacto. A regra "prioridade mede impacto e prazo, não o tom" corrigiu sem quebrar as críticas verdadeiras. A regra de sentimento da v2 apertou demais (empurrou frustrado/irritado para neutro); a **v2.1** passou a julgar sentimento pela situação e, depois, por regra determinística no código. O rascunho inventou caminho de menu → regra anti-invenção. E ficou a lição de medição: com modelo probabilístico, mede-se **taxa de acerto e variação**, não perfeição.

### 17.2 Bateria de 30 (23–24/12/2026)
30 tickets disparados via webhook por script PowerShell. Série: **v8 109/120 (90,8%) → v9 112/120 (93,3%) → v10 112/120 (93,3%)**, cada versão corrigindo os erros da anterior (relatório vazio, lentidão de API, sistema fora do ar, DUIMP rejeitada, anexo mencionado zerando falta_informacao etc.).

![Log da bateria de 30](log-bateria-30.jpg)
![Bateria via PowerShell](bateria-powershell.jpg)

### 17.3 Bateria de 50 (24–25/12/2026) — a régua final
50 tickets (30 originais + 20 de Comércio Exterior), 200 campos:

| Prompt | Placar | Leitura |
|---|---|---|
| v10 | 181/200 (90,5%) | base maior de casos expôs erros novos |
| v11 | 194/200 (97%) | categoria 50/50, falta 50/50 |
| v12 (fluxo v12) | 193/200 (96,5%) | score rascunho 3,9/4, ~5,7s, ~US$ 0,00029/ticket |
| v12 (prompt) | **196/200 (98%)** | melhor placar da série |
| v13 | 195/200 (97,5%) | corrigiu cadastro e certificado; oscilaram 3 prioridades de fronteira |

Leitura honesta registrada no repo: o patamar estabilizou em **~97–98%**, e a variação de ±3 campos entre execuções é oscilação normal de modelo probabilístico, não regressão. Os erros restantes são de fronteira (prioridade um degrau fora, sentimento neutro onde o gabarito diz frustrado).

![Log da bateria de 50 com prompt v13 (1)](log-bateria-50-v14-1.jpg)
![Log da bateria de 50 com prompt v13 (2)](log-bateria-50-v14-2.jpg)

**Números atuais para apresentar o projeto**: 196/200 campos (98%) no melhor placar, 195/200 (97,5%) na última bateria, score médio do rascunho 3,9/4, duração média ~5,7s, custo estimado ~US$ 0,00029 por ticket.

## 18. Evolução versão a versão (v1 → v14)

| Versão | Data | O que entrou |
|---|---|---|
| **v1** | 21/12 | Formulário → LLM classifica (JSON) → base por categoria → rascunho → Switch → card Trello. Bateria de 10: 33/40. |
| **v2 / v2.1** | 21/12 | Regras de calibração (tom ≠ impacto); sentimento por situação e depois por regra. 35/40. Publicado no GitHub e postado no LinkedIn no mesmo dia. |
| **v3** | 23/12 | **PreFiltro determinístico** (impacto/prazo/tom/descrição curta) alimentando o prompt; validação robusta da saída do LLM; **redação de dados sensíveis**; log em planilha via Apps Script. |
| **v8** | 23/12 | Campo `confianca` + **teto determinístico 0,5** + lista **Revisar** (`confianca < 0,6`); entrada **webhook**; bateria de 30 automatizada (109/120). |
| **v9/v10** | 24/12 | Log com confiança e sinais; **fallback determinístico** quando o LLM falha (confiança 0,4 → Revisar); **Remove Duplicates** exato. Bateria de 30: 112/120. |
| **v11** | 24/12 | **Loop de feedback** (correcao-feedback); **dashboard**; **RAG com embeddings** (top-3) e **deduplicação semântica** (≥0,80, últimos 100); **equipe + SLA** no card; prompt v11; bateria de 50: 194/200. |
| **v12** | 25/12 | **Trilha da decisão** no card; SLA em **horário de Brasília**; **AvaliaRascunho** (4 checagens, score 0–4); base **8→24 itens**; **custo/latência** por ticket no log e dashboard. Bateria: 193/200. |
| **v13** | 25/12 | Prompt de classificação **v12** (196/200, melhor placar); formulário validado como entrada; workflow **alerta-sla**; **testes do pré-filtro** no repo. |
| **v14** | 25/12 | **Entrada por e-mail IMAP**; **anexo** no formulário (nome registrado no card); prompt **v13** (195/200); **métricas por equipe e correções** no dashboard; alerta de SLA **validado** comentando sozinho; **CI** no GitHub Actions com badge. |

![Fluxo na v8](fluxo-n8n-v8.jpg)
*O fluxo na v8, antes de RAG, fallback e trilha.*

## 19. Publicação: GitHub e LinkedIn

**GitHub** — `LucasVissotto/triagem-inteligente-tickets`, público desde 21/12/2026. Conteúdo: `workflow.json`, `workflow-correcao-feedback.json` e `workflow-alerta-sla.json` **sanitizados** (sem credenciais, sem pinned data, URL do Apps Script substituída por placeholder), `prompts.md` (todos os prompts versionados), `avaliacao.md` (todas as baterias), `README.md` + `README.en.md`, `apps-script.gs`, `docker-compose.yml`, `scripts/` (baterias e testes) e `docs/` com 28 prints. Cada versão foi publicada com commit próprio e prints da evidência (log da bateria, card gerado, dashboard) — o repo conta a história com prova, não só com texto.

**LinkedIn** — post de lançamento em 21/12/2026 (só em português, com link do GitHub, sem pergunta de engajamento), projeto como primeiro item do "Em destaque" do perfil. Nos comentários, um colega (Pedro Henrique Rodrigues Mansano) sugeriu pré-filtro determinístico e, depois, registrar no card qual regra decidiu — as duas sugestões foram **implementadas** (v3 e v12) e respondidas com o resultado. Post de evolução ficou para quando o autor quiser; vídeo de demo foi descartado por ele.

## 20. Limitações conhecidas e próximos passos possíveis

Registradas sem maquiagem, como no README:

- Roda **local** (n8n Community no Docker): com o computador/n8n fechado, nenhuma entrada ou alerta funciona. Produção exigiria hospedar o n8n ou migrar o fluxo.
- O **anexo** é registrado pelo nome; o arquivo em si não sobe para o card (limite dos nós Code com binário).
- A **deduplicação semântica** guarda só os últimos 100 tickets, em memória do workflow.
- **Custo é estimativa** por tamanho de texto, não medição da API.
- A base de conhecimento é uma planilha de 24 itens — suficiente para o estudo; em escala, pediria banco vetorial de verdade.
- O classificador oscila ±3 campos entre execuções idênticas (modelo probabilístico): por isso existem teto de confiança, lista Revisar e trilha de auditoria.
- Próximos passos naturais: hospedar o fluxo, subir o anexo de verdade, relatório automático de erros a partir da aba de correções, e alerta de SLA também por e-mail/WhatsApp.

## 21. Arquivos de referência

| Arquivo | O que é |
|---|---|
| `prefiltro-v13.js` | Sinais determinísticos, redação de dados sensíveis, normalização das entradas |
| `prompt-classificacao-v13.txt` | Prompt completo do classificador (enums, calibração, sinais) |
| `resumo-final-v13.js` | Equipe, SLA, teto por duplicado, trilha da decisão |
| `avalia-rascunho-v12.js` | 4 checagens do rascunho, score, custo e latência |
| `busca-semantica-v11.js` | Cosseno, RAG top-3, deduplicação semântica (limiar 0,80 no workflow publicado) |
| `filtra-sla-estourado.js` | Cards críticos parados há mais de 1h |
| `testes-prefiltro.js` | 5 testes dos sinais, rodados no CI |
| `apps-script-v12.js` | `doPost` do log e das correções (colunas A–M) |
| `descricao-card-v13.txt` | Template da descrição dos 5 cards |
| `triagem-repo/` | Cópia local do repositório público (workflows sanitizados, prompts, avaliação, prints em `docs/`) |

---

*Resumo gerado em 25/12/2026 a partir dos arquivos reais do projeto. Sem chaves, tokens ou URLs privadas — como no repositório público.*
