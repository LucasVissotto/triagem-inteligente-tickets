# Bateria de 50 tickets — envia um a um para o webhook do n8n
$Url = "http://localhost:5678/webhook/triagem"

$Tickets = @(
  @{ titulo = "Senha expirada"; descricao = "Minha senha expirou e o link de redefinição não chega no meu e-mail." },
  @{ titulo = "Relatório com erro 500"; descricao = "Ao exportar o relatório mensal aparece erro 500 e a tela fecha. Preciso dele para a reunião de amanhã." },
  @{ titulo = "Cadastro de usuário"; descricao = "Sou novo na empresa e não sei onde fica a tela de cadastro de usuários." },
  @{ titulo = "Integração parada"; descricao = "Desde as 8h nenhum pedido entra pela API, todos retornam timeout. A operação está parada." },
  @{ titulo = "Telas lentas"; descricao = "As telas demoram uns 30 segundos para abrir desde ontem, mas consigo trabalhar." },
  @{ titulo = "Acesso novo analista"; descricao = "Preciso liberar acesso de consulta para a analista que entra segunda-feira." },
  @{ titulo = "Valor divergente"; descricao = "O total do relatório não bate com a soma das notas. Podem verificar?" },
  @{ titulo = "Urgente!!!"; descricao = "URGENTE, preciso de ajuda agora!!!" },
  @{ titulo = "Documento não transmite"; descricao = "O documento de exportação não transmite e o embarque é hoje às 16h." },
  @{ titulo = "Sugestão de filtro"; descricao = "Seria bom ter um filtro por período na tela de consulta." },
  @{ titulo = "Usuário bloqueado"; descricao = "Meu usuário foi bloqueado depois de errar a senha três vezes, preciso voltar a trabalhar." },
  @{ titulo = "DUIMP rejeitada"; descricao = "A DUIMP foi rejeitada com erro de validação e o desembaraço é hoje." },
  @{ titulo = "Como exporto para Excel?"; descricao = "Não encontro o botão para exportar a consulta para Excel, podem me orientar?" },
  @{ titulo = "API retornando 403"; descricao = "Desde ontem a integração retorna 403 em todas as chamadas de consulta de status." },
  @{ titulo = "Consulta demorando"; descricao = "A consulta de documentos demora mais de um minuto desde a atualização de ontem." },
  @{ titulo = "Acesso ao módulo fiscal"; descricao = "Solicito acesso ao módulo fiscal para a contadora externa, a partir da semana que vem." },
  @{ titulo = "Relatório vazio"; descricao = "O relatório de embarques veio vazio neste mês." },
  @{ titulo = "Sistema fora do ar"; descricao = "Ninguém na filial consegue acessar o sistema desde as 7h, a operação está parada." },
  @{ titulo = "Erro ao salvar"; descricao = "Ao salvar o cadastro aparece mensagem de erro e nada é gravado." },
  @{ titulo = "Melhoria no dashboard"; descricao = "Seria útil um gráfico de embarques por mês no dashboard inicial." },
  @{ titulo = "Troca de senha"; descricao = "Como faço para trocar minha senha antes que ela expire?" },
  @{ titulo = "Portal Único indisponível"; descricao = "O Portal Único não responde e temos declaração para registrar hoje." },
  @{ titulo = "Webservice lento"; descricao = "O webservice de consulta responde, mas leva 20 segundos por chamada desde ontem." },
  @{ titulo = "Divergência de imposto"; descricao = "O valor do imposto calculado está diferente do esperado no documento de ontem, anexo o print." },
  @{ titulo = "Acesso de auditor"; descricao = "Preciso de acesso somente leitura para o auditor que começa no mês que vem." },
  @{ titulo = "Tela branca"; descricao = "A tela de consulta abre em branco para mim desde hoje de manhã." },
  @{ titulo = "Lentidão geral"; descricao = "O sistema inteiro está lento para toda a equipe desde ontem, mas ninguém parou." },
  @{ titulo = "Ajuda"; descricao = "Preciso de ajuda com um problema aqui." },
  @{ titulo = "Login de outro usuário"; descricao = "Consigo entrar com meu usuário, mas o da minha colega não entra e ela tem prazo hoje." },
  @{ titulo = "Novo relatório"; descricao = "Gostaria de um relatório novo de custos por cliente para o próximo trimestre." },
  @{ titulo = "DUIMP com divergência de NCM"; descricao = "A DUIMP foi rejeitada porque a NCM informada diverge da fatura, e o navio atraca amanhã." },
  @{ titulo = "Portal Único fora do ar"; descricao = "O Portal Único está fora do ar desde cedo e temos duas declarações para registrar hoje." },
  @{ titulo = "Como consulto o OSGT?"; descricao = "Não sei onde consultar o andamento do processo no OSGT, podem me mostrar o caminho?" },
  @{ titulo = "Certificado de origem não emite"; descricao = "O certificado de origem não emite, aparece erro de validação, e o embarque é hoje à tarde." },
  @{ titulo = "Drawback vencendo"; descricao = "O ato concessório de drawback vence na semana que vem e não consigo prorrogar pela tela." },
  @{ titulo = "DUIMP lenta"; descricao = "A tela da DUIMP demora muito para carregar desde ontem, mas consigo registrar." },
  @{ titulo = "Acesso ao Portal Único"; descricao = "Preciso liberar acesso ao Portal Único para o despachante que começa na segunda-feira." },
  @{ titulo = "Imposto de importação divergente"; descricao = "O II calculado na DUIMP está maior que o simulado, anexo os dois prints." },
  @{ titulo = "Integração Siscomex falhando"; descricao = "Desde as 6h as consultas ao Siscomex retornam erro e nenhuma declaração foi registrada. A operação parou." },
  @{ titulo = "Relatório de drawback vazio"; descricao = "O relatório de comprovação de drawback veio vazio neste mês." },
  @{ titulo = "Senha do certificado digital"; descricao = "O certificado digital venceu e não consigo assinar as declarações, tenho prazo hoje." },
  @{ titulo = "Sugestão de alerta"; descricao = "Seria bom receber alerta quando a DUIMP muda de canal." },
  @{ titulo = "Canal vermelho"; descricao = "A declaração caiu em canal vermelho e precisamos liberar a carga hoje, o cliente está cobrando." },
  @{ titulo = "Como gero o relatório de DUIMP?"; descricao = "Onde gero o relatório de DUIMPs registradas no mês?" },
  @{ titulo = "Webservice de câmbio lento"; descricao = "O webservice de cotação de câmbio responde, mas leva 15 segundos por chamada desde ontem." },
  @{ titulo = "Usuário do OSGT bloqueado"; descricao = "Meu usuário do OSGT foi bloqueado e preciso voltar a trabalhar." },
  @{ titulo = "Valor FOB divergente"; descricao = "O valor FOB do relatório não bate com a invoice. Podem verificar?" },
  @{ titulo = "Urgente liberação!!!"; descricao = "URGENTE, preciso liberar isso agora!!!" },
  @{ titulo = "Acesso de auditor fiscal"; descricao = "Preciso de acesso somente leitura ao módulo de importação para a auditoria do mês que vem." },
  @{ titulo = "Tela do Portal Único em branco"; descricao = "A tela de registro do Portal Único abre em branco para mim desde hoje de manhã." }
)

$i = 0
foreach ($t in $Tickets) {
  $i++
  $Body = $t | ConvertTo-Json
  try {
    Invoke-RestMethod -Uri $Url -Method Post -ContentType "application/json; charset=utf-8" -Body ([System.Text.Encoding]::UTF8.GetBytes($Body)) | Out-Null
    Write-Host "$i/50 enviado: $($t.titulo)"
  } catch {
    Write-Host "$i/50 FALHOU: $($t.titulo) - $($_.Exception.Message)"
  }
  Start-Sleep -Seconds 3
}
Write-Host "Bateria concluída."
