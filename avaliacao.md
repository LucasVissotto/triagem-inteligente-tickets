# Avaliação — Sessão 1 da triagem inteligente de tickets

Data: 21/12/2026. Ambiente: n8n Community local (Docker Desktop + WSL 2), workflow `triagem-tickets`: formulário (titulo/descricao) → Basic LLM Chain → OpenAI Chat Model (gpt-4o-mini). Prompt de classificação v1 do kit da sessão 1. 10 tickets fictícios rodados pelo formulário, ~300 tokens por classificação.

## Resultados (esperado → modelo)

| # | Ticket | Categoria esperada → modelo | Prioridade esperada → modelo | Sentimento esperado → modelo | falta_informacao esperado → modelo |
|---|---|---|---|---|---|
| 1 | Não consigo entrar no sistema | acesso_login → acesso_login ✓ | media → alta ✗ | neutro → frustrado ✗ | false → false ✓ |
| 2 | Erro ao gerar relatório | dados_relatorio → dados_relatorio ✓ | alta → alta ✓ | frustrado → frustrado ✓ | false → false ✓ |
| 3 | Como cadastro um novo usuário? | duvida_uso → duvida_uso ✓ | baixa → baixa ✓ | neutro → neutro ✓ | false → false ✓ |
| 4 | Integração parou | integracao_api → integracao_api ✓ | critica → critica ✓ | irritado → irritado ✓ | false → false ✓ |
| 5 | Sistema lento | performance → performance ✓ | media → media ✓ | frustrado → neutro ✗ | false → false ✓ |
| 6 | Acesso para novo analista | solicitacao_acesso → solicitacao_acesso ✓ | baixa → media ✗ | neutro → neutro ✓ | false → false ✓ |
| 7 | Valor divergente | dados_relatorio → dados_relatorio ✓ | media → media ✓ | neutro → neutro ✓ | true → false ✗ |
| 8 | Urgente!!! (sem problema descrito) | outro → outro ✓ | media → critica ✗ | irritado → irritado ✓ | true → true ✓ |
| 9 | Documento não transmite (embarque hoje) | erro_sistema → erro_sistema ✓ | critica → critica ✓ | frustrado → frustrado ✓ | false → false ✓ |
| 10 | Sugestão de filtro | outro → duvida_uso ✗ | baixa → baixa ✓ | neutro → neutro ✓ | false → false ✓ |

## Placar da v1

- Categoria: 9/10
- Prioridade: 7/10
- Sentimento: 8/10
- falta_informacao: 9/10
- JSON válido e somente JSON: 10/10

## Achados

1. **Prioridade superestimada**: os 3 erros de prioridade (tickets 1, 6 e 8) foram todos para cima. O modelo trata "importante" e tom urgente como urgência operacional.
2. **Tom ≠ impacto**: ticket 8 ("URGENTE!!!", sem problema descrito) virou critica; ticket 9 (embarque hoje) também critica — o modelo não distinguiu urgência no tom de impacto com prazo.
3. **falta_informacao subestimado**: ticket 7 (divergência sem período nem anexos) veio false; deveria ser true.
4. **Sugestão ≠ dúvida**: ticket 10 (pedido de melhoria) foi classificado duvida_uso; o esperado era outro.

## Regras candidatas para o prompt v2 (sessão 5)

- Prioridade mede impacto e prazo, não tom: urgência escrita ("urgente", caixa alta, exclamações) sem impacto descrito não eleva a prioridade; sem problema descrito, prioridade media e falta_informacao true.
- Pedido sem impacto imediato e sem prazo hoje (ex.: acesso para quem entra na semana que vem) é baixa, mesmo sendo importante.
- Divergência de valores/relatório sem período, documento ou anexo informados: falta_informacao true.
- Sugestão de melhoria ou nova funcionalidade é categoria outro, não duvida_uso.
- Sentimento: frustrado exige sinal no texto (reclamação, repetição, prazo apertado); relato factual é neutro mesmo quando o problema é sério.
# Prompt de classificação v2 — triagem de tickets

Criado em 21/12/2026, na sessão 5. É o prompt v1 mais o bloco "Regras de calibração", com uma regra para cada erro medido na avaliação da sessão 1 (`avaliacao-sessao1-triagem-tickets-lucas.md`): prioridade superestimada (tickets 1, 6, 8), tom urgente confundido com impacto (8), falta_informacao subestimado (7), sugestão classificada como dúvida (10) e sentimento sem sinal no texto (1, 5).

```
Você é o classificador de triagem de um suporte técnico B2B de sistemas.
Analise o ticket e responda SOMENTE com um JSON válido, sem markdown e sem texto extra, neste formato:
{"categoria": "...", "prioridade": "...", "sentimento": "...", "causa_provavel": "...", "falta_informacao": true/false}

Categorias permitidas: acesso_login, erro_sistema, duvida_uso, integracao_api, performance, dados_relatorio, solicitacao_acesso, outro
Prioridades: baixa, media, alta, critica
- critica: operação do cliente parada ou prazo legal/embarque em risco hoje
- alta: função importante indisponível, sem contorno
- media: problema com contorno possível ou dúvida que bloqueia uma tarefa
- baixa: dúvida geral, pedido sem urgência
Sentimento: neutro, frustrado, irritado
causa_provavel: uma frase curta, sem inventar dado que não está no ticket.
falta_informacao: true se não dá para agir sem perguntar algo ao cliente.

Regras de calibração:
- Prioridade mede impacto e prazo, não o tom. Palavras como "urgente", caixa alta e exclamações, sem impacto descrito, NÃO elevam a prioridade. Se o ticket não descreve problema nenhum, prioridade media e falta_informacao true.
- Pedido sem impacto imediato e sem prazo hoje (ex.: acesso para quem entra na semana que vem, sugestão de melhoria) é baixa, mesmo sendo importante.
- Problema de acesso de um único usuário, sem operação parada e sem prazo hoje, é media, não alta.
- Divergência de valores ou relatório sem período, documento ou anexo informados: falta_informacao true.
- Sugestão de melhoria ou pedido de nova funcionalidade é categoria outro, não duvida_uso.
- Sentimento frustrado exige sinal no texto: reclamação, repetição do problema ou prazo apertado. Relato factual de problema, mesmo sério, é neutro. Irritado é para cobrança agressiva, caixa alta ou urgência sem descrição.

Ticket:
Título: {{ $json.titulo}}
Descrição: {{ $json.descricao}}
```

## Avaliação v1 vs v2

Reexecução dos mesmos 10 tickets fictícios da sessão 1, iniciada em 21/12/2026 à noite, com os nós Trello ativos (cards criados nas listas por prioridade). Resultados parciais registrados conforme Lucas roda:

| # | Ticket | v2: categoria / prioridade / sentimento / falta_informacao | vs gabarito |
|---|---|---|---|
| 1 | Não consigo entrar no sistema | acesso_login / media / neutro / false | 4/4 ✓ (v1 errava prioridade e sentimento) |
| 2 | Erro ao gerar relatório | dados_relatorio / alta / neutro / false | 3/4 — sentimento neutro, gabarito frustrado (v1 acertava); a regra nova de sentimento pode ter apertado demais aqui |

Faltam os tickets 3 a 10. Os decisivos são 6 (esperado baixa), 7 (falta_informacao true), 8 (media, não critica) e 10 (categoria outro, baixa).

## Resultado final da bateria v2 (21/12/2026)

| Campo | v1 | v2 |
|---|---|---|
| Categoria | 9/10 | **10/10** |
| Prioridade | 7/10 | **10/10** |
| Sentimento | 8/10 | 5/10 |
| falta_informacao | 9/10 | **10/10** |
| JSON válido | 10/10 | 10/10 |
| Total de campos | 33/40 | **35/40** |

Resultados v2 por ticket (categoria/prioridade/sentimento/falta_informacao):
1. acesso_login/media/neutro/false — perfeito (v1 errava prioridade e sentimento)
2. dados_relatorio/alta/neutro/false — sentimento esperado frustrado (v1 acertava)
3. duvida_uso/baixa/neutro/false — perfeito
4. integracao_api/critica/neutro/false — sentimento esperado irritado (v1 acertava)
5. performance/media/neutro/false — sentimento esperado frustrado (v1 também errava)
6. solicitacao_acesso/baixa/neutro/false — perfeito (v1 errava prioridade)
7. dados_relatorio/media/neutro/true — perfeito (v1 errava falta_informacao)
8. outro/media/neutro/true — prioridade corrigida de critica para media; sentimento esperado irritado (v1 acertava)
9. erro_sistema/critica/neutro/false — sentimento esperado frustrado (v1 acertava)
10. outro/baixa/neutro/false — perfeito (v1 errava categoria)

### Leitura

- As regras de calibração corrigiram **todos** os erros de categoria, prioridade e falta_informacao. Prioridade — o campo que decide a fila e a lista do Trello — foi de 7/10 para 10/10, sem quebrar as críticas verdadeiras (tickets 4 e 9 continuaram critica).
- A regra de sentimento **regrediu**: ao exigir sinal explícito de frustração, empurrou para neutro os tickets 2, 4, 8 e 9, que a v1 acertava. Trade-off mensurável de calibração.
- Achado no rascunho (ticket 3): o segundo LLM inventou um caminho de menu ("Configurações → Usuários → Adicionar Novo Usuário") que não estava na base de conhecimento.

### Ajustes candidatos para a v2.1

- Sentimento: frustrado também quando há operação parada, prazo apertado/estourando ou problema repetido, mesmo em relato factual; irritado para caixa alta, cobrança agressiva ou urgência sem descrição; neutro para pedidos e dúvidas de rotina.
- Rascunho de resposta: não inventar caminho de menu, tela ou botão que não esteja na solução padrão; se não estiver, dizer que vai confirmar o passo a passo.

## Ajuste v2.1 (21/12/2026, mesma noite)

Duas trocas de regra: sentimento passa a considerar a situação (operação parada, prazo hoje/amanhã, problema desde ontem = frustrado mesmo em relato factual; caixa alta/exclamações/urgência sem descrição = irritado; rotina = neutro) e o rascunho ganha regra anti-invenção (não inventar caminho de menu/tela/botão fora da solução padrão).

Reteste dos 7 tickets afetados, com cards ativos:
- Ticket 2 (relatório): sentimento frustrado ✓ (recuperado), alta mantida
- Ticket 4 (integração): sentimento frustrado (gabarito irritado; saiu do neutro), critica mantida
- Ticket 9 (documento): sentimento frustrado ✓, critica mantida
- Ticket 3 (cadastro): neutro/baixa mantidos; rascunho não inventou caminho de menu, disse que vai verificar e retornar ✓
- Ticket 1 (senha): neutro/media mantidos ✓, mas falta_informacao veio true (gabarito false) — variação do modelo entre rodadas; o mesmo ticket já produziu os dois valores
- Ticket 5 (sistema lento): sentimento continuou neutro (gabarito frustrado)
- Ticket 8 (URGENTE!!!): sentimento continuou neutro (gabarito irritado); prioridade media e falta_informacao true corretos

Leitura: sentimento estimado em 7–8/10 na v2.1, contra 5/10 na v2 e 8/10 na v1, sem regredir categoria/prioridade. Com modelo probabilístico, reportar taxa e variação entre rodadas, não perfeição.

## v3 — pré-filtro determinístico (23/12/2026)

Nó Code `PreFiltro` entre o formulário e o classificador, extraindo sinais por regras fixas: impacto (alto/medio/baixo), prazo (hoje/curto/sem_prazo), tom_urgente e descricao_curta. O prompt passou a receber os sinais: critica somente com impacto alto E prazo hoje; impacto alto sem prazo hoje é alta; prazo sem impacto alto não vira critica; tom urgente com impacto baixo é ignorado.

Teste dirigido nos dois casos decisivos:
- Ticket 9 (documento, embarque hoje): impacto alto + prazo hoje → erro_sistema/critica/frustrado/false (4/4).
- Ticket 8 (URGENTE!!! sem descrição): outro/media/neutro/true — prioridade segurada, sem inflar para critica.

### Robustez da saída + sentimento por regra (23/12/2026)

Nó `Classificacao` passou a extrair o JSON mesmo com texto extra/markdown, validar categoria/prioridade/sentimento contra listas permitidas e usar padrões seguros em vez de quebrar o fluxo. Sentimento ganhou regra determinística: tom urgente + impacto baixo = irritado. No ticket 8, o modelo devolveu neutro e a regra corrigiu para irritado na saída — outro/media/irritado/true, 4/4.

### Log de execuções em planilha (23/12/2026)

Nó `LogPlanilha` em paralelo com o Switch, após o ResumoFinal: POST para Apps Script que grava cada ticket em planilha Google Sheets (data/hora, título, categoria, prioridade, sentimento, falta_informacao e sinais do pré-filtro), com Continue On Fail para nunca travar a criação do card. Primeira linha validada com o ticket 8. No workflow.json público, a URL de implantação é substituída por placeholder.

### Redação de dados sensíveis (23/12/2026)

O PreFiltro passou a mascarar e-mail, CPF, CNPJ e telefone (`[email]`, `[cpf]`, `[cnpj]`, `[telefone]`) antes de qualquer chamada ao LLM; card e log também recebem só o texto limpo. Validado com ticket fictício contendo os três dados.

### Confiança + lista Revisar (23/12/2026)

O classificador passou a devolver também `confianca` (0 a 1). Como o modelo se declara confiante demais em ticket vago, a garantia é determinística no nó `Classificacao`: se `falta_informacao` é true **ou** a descrição é curta, a confiança tem teto de 0.5. No Switch, a primeira regra é `confianca < 0.6` → card na lista **Revisar** do Trello, antes das regras de prioridade: classificação incerta não entra na fila como se fosse certeza. Validado com ticket vago (“Problema” / “Não está funcionando direito aqui.”) → card `[revisar] Problema`.

## Bateria de 30 tickets (23/12/2026)

Avaliação ampliada de 10 para 30 tickets fictícios com gabarito (os 10 originais + 20 novos, incluindo casos de Comércio Exterior como DUIMP e Portal Único, e armadilhas como ticket vago, sugestão de melhoria e prazo sem impacto). Método automatizado: nó Webhook como segunda entrada do fluxo e script PowerShell (`scripts/rodar-bateria-30.ps1`) disparando os 30 tickets um a um; o resultado foi lido do log em planilha e comparado ao gabarito campo a campo.

| Campo | Acerto |
|---|---|
| Categoria | 27/30 |
| Prioridade | 26/30 |
| Sentimento | 27/30 |
| falta_informacao | 29/30 |
| **Total** | **109/120 (90,8%)** |

Erros principais:

- **Relatório vazio** foi o pior caso: alta/frustrado/false contra gabarito media/neutro/true — o modelo tratou como urgência e não pediu o período.
- **Webservice lento**: performance/alta em vez de integracao_api/media.
- **Sistema fora do ar**: acesso_login em vez de erro_sistema (prioridade critica certa).
- **Cadastro de usuário**: solicitacao_acesso em vez de duvida_uso (caso discutível; o gabarito poderia ceder).
- Prioridade um degrau acima do gabarito em **Usuário bloqueado** e **Tela branca**.

Leitura: 90,8% em amostra 3x maior que a bateria original, com o campo mais crítico para a operação (falta_informacao, que decide se dá para agir) em 29/30. Os erros restantes são de fronteira entre categorias vizinhas e de um degrau de prioridade, não de inversão (nenhuma crítica verdadeira virou baixa, nem ticket vago virou critica).

## Evolução da bateria de 30: v8 → v9 → v10 (24/12/2026)

Cada rodada corrigiu, com regras explícitas no prompt, os padrões de erro da rodada anterior, e a mesma bateria de 30 tickets foi reexecutada pelo webhook (resultado lido do log em planilha, que na v9 ganhou a coluna `confianca`).

| Campo | v8 | v9 | v10 |
|---|---|---|---|
| Categoria | 27/30 | 28/30 | 28/30 |
| Prioridade | 26/30 | 28/30 | 27/30 |
| Sentimento | 27/30 | 27/30 | 24/30 |
| falta_informacao | 29/30 | 29/30 | 29/30 |
| **Total** | **109/120 (90,8%)** | **112/120 (93,3%)** | **112/120 (93,3%)** |

Nota de medição da v10: 29 dos 30 tickets foram conferidos linha a linha no log (108/116 campos); o placar de 112/120 assume o último ticket (Novo relatório, outro/baixa/neutro/false nas rodadas anteriores) correto também na v10.

### Correções da v9 (sobre os erros da v8)

- Relatório vazio/sem dados e sem período: dados_relatorio, media, neutro, falta_informacao true — não é urgência.
- Lentidão em API/webservice/integração é integracao_api, não performance (performance é tela/consulta do usuário final).
- Sistema fora do ar para vários usuários é erro_sistema, não acesso_login.
- Pergunta de onde fica/como usar uma tela é duvida_uso, mesmo envolvendo cadastro.

Resultado v9: Relatório vazio, Sistema fora do ar e Cadastro de usuário passaram a acertar tudo; Webservice lento virou integracao_api (prioridade ainda um degrau acima). Erros restantes: DUIMP rejeitada como outro, Lentidão geral como erro_sistema, Tela branca alta em vez de media, Divergência de imposto pedindo informação já anexada e sentimento neutro em três casos de frustrado.

### Correções da v10 (sobre os erros da v9)

- DUIMP/declaração/documento de Comércio Exterior rejeitado ou com erro de validação é erro_sistema.
- Lentidão geral do sistema, mesmo para toda a equipe, é performance.
- Lentidão ou tela em branco de um único usuário, sem operação parada e sem prazo hoje, é media.
- Se o ticket menciona anexo/print/documento enviado, falta_informacao false.
- Sentimento frustrado também para usuário bloqueado/sem conseguir trabalhar e outra pessoa bloqueada com prazo hoje.

Resultado v10: DUIMP, prioridade do Webservice lento, Divergência de imposto e categoria da Lentidão geral corrigidos. Em compensação, o sentimento voltou a neutro em cinco casos (Consulta demorando, Erro ao salvar, Webservice lento, Tela branca e Lentidão geral), Tela branca virou performance, Usuário bloqueado veio alta e Lentidão geral media. Total igual ao da v9: ajustar um padrão faz outro oscilar — com modelo probabilístico, o registro honesto é a série de medições, não um número único.


## Bateria de 50 tickets: prompt v10 → v11 (24/12/2026)

A bateria cresceu de 30 para 50 tickets (30 originais + 20 novos de Comércio Exterior: DUIMP, Portal Único, OSGT, drawback, certificado digital, canal vermelho), com gabarito definido antes da execução. Script: `scripts/rodar-bateria-50.ps1`.

| Campo | Prompt v10 | Prompt v11 |
|---|---|---|
| Categoria | 45/50 | 50/50 |
| Prioridade | 44/50 | 46/50 |
| Sentimento | 42/50 | 48/50 |
| falta_informacao | 50/50 | 50/50 |
| **Total** | **181/200 (90,5%)** | **194/200 (97%)** |

Leitura: o placar caiu de 93,3% (bateria de 30) para 90,5% ao ampliar a bateria — os 20 casos novos são mais difíceis e expuseram padrões que a bateria menor não tinha (drawback como dúvida, DUIMP lenta como dados_relatorio, certificado digital como outro, sentimento neutro demais). Bateria maior, número mais confiável. As regras novas do prompt v11 corrigiram esses padrões: categoria e falta_informacao fecharam 50/50.

Erros restantes na v11 (6 campos): prioridade alta em vez de critica em DUIMP rejeitada, Portal Único indisponível e Portal Único fora do ar; media em vez de alta em Lentidão geral; sentimento neutro em vez de frustrado em Consulta demorando e Erro ao salvar. São erros de fronteira de um degrau — nenhuma crítica verdadeira virou baixa, nenhum ticket vago virou critica.

Série completa de medições: 33/40 → 35/40 (10 tickets) · 109/120 → 112/120 → 112/120 (30 tickets) · 181/200 → **194/200 (97%)** (50 tickets).

## Bateria de 50 tickets na v12 (25/12/2026)

Mesma bateria de 50 tickets reexecutada na v12 completa — com a base de conhecimento ampliada (8 → 24 itens), o nó `AvaliaRascunho` no fluxo e custo/latência gravados no log. Objetivo: confirmar que a classificação se mantém e medir o rascunho pela primeira vez em escala.

| Métrica | v11 | v12 |
|---|---|---|
| Classificação (4 campos × 50) | 194/200 (97%) | **193/200 (96,5%)** |
| Score médio do rascunho (0–4) | — | **3,9/4** |
| Duração média por ticket | — | ~5,7s |
| Custo estimado por ticket | — | ~US$ 0,00029 |

Erros restantes na v12 (7 campos): prioridade um degrau fora do gabarito em 4 casos de fronteira e sentimento neutro em vez de frustrado em 3. Nenhuma inversão grave — o padrão de erro continua sendo fronteira, não troca de sentido.

Leitura: a classificação praticamente manteve o patamar da v11 (96,5% vs 97% — um campo de diferença, dentro da oscilação normal de modelo probabilístico) mesmo com a base maior e o fluxo mais longo. O ganho da v12 não é placar de classificação: é o rascunho agora medido (3,9/4 nas 4 checagens determinísticas) e o custo/latência visíveis por ticket.

![Log da bateria de 50 na v12 (parte 1)](docs/log-bateria-50-v12-1.jpg)

![Log da bateria de 50 na v12 (parte 2)](docs/log-bateria-50-v12-2.jpg)

*Log da bateria v12: score do rascunho, duração e custo estimado por ticket nas colunas novas.*

## Bateria de 50 tickets com prompt v12 (25/12/2026)

Mesma bateria reexecutada com o prompt de classificação v12 (regras derivadas dos 7 erros da bateria v12). Formulário validado como entrada no mesmo dia: ticket enviado pelo form gerou card critica com trilha da decisão, score 4/4 e SLA em horário de Brasília.

| Métrica | v12 (prompt v11) | prompt v12 |
|---|---|---|
| Classificação (4 campos × 50) | 193/200 (96,5%) | **196/200 (98%)** |
| Score médio do rascunho (0–4) | 3,9/4 | **3,9/4** |

Erros restantes (4 campos): cadastro de usuário classificado como duvida_uso em vez de solicitacao_acesso; sentimento neutro no caso de NCM com embarque amanhã; dois casos de certificado como critica em vez de alta. Melhor placar da série: 33/40 → 35/40 · 109/120 → 112/120 → 112/120 · 181/200 → 194/200 → 193/200 → **196/200 (98%)**.

![Log da bateria de 50 com prompt v12 (parte 1)](docs/log-bateria-50-v13-1.jpg)

![Log da bateria de 50 com prompt v12 (parte 2)](docs/log-bateria-50-v13-2.jpg)

![Card gerado a partir do formulário](docs/card-formulario-v13.jpg)

*Card critica criado a partir de ticket enviado pelo formulário, com trilha da decisão e score do rascunho.*

## Bateria de 50 tickets com prompt v13 (25/12/2026)

Mesma bateria reexecutada com o prompt de classificação v13. Resultado: **195/200 campos (97,5%)**, score médio do rascunho 3,9/4. Cadastro de usuário e certificado digital foram corrigidos; oscilaram três prioridades de fronteira novas (consulta demorando e webservice lento como alta, lentidão geral como media), além de sentimento neutro no NCM e certificado de origem como critica.

Série completa da bateria de 50: 181/200 (prompt v10) → 194/200 (v11) → 193/200 (v12) → 196/200 (prompt v12) → **195/200 (prompt v13)**. A leitura honesta: o patamar estabilizou em ~97–98%, e a variação de ±3 campos entre execuções é oscilação normal de modelo probabilístico, não regressão.

![Log da bateria de 50 com prompt v13 (parte 1)](docs/log-bateria-50-v14-1.jpg)

![Log da bateria de 50 com prompt v13 (parte 2)](docs/log-bateria-50-v14-2.jpg)

![Card gerado a partir de e-mail](docs/card-email-v14.jpg)

*Card critica criado a partir de ticket recebido por e-mail (IMAP), com trilha da decisão e score 4/4.*

![Quadro com alerta de SLA](docs/quadro-alerta-sla-v14.jpg)

*Quadro após a bateria: o card critica parado recebeu comentário automático do workflow de alerta de SLA.*
