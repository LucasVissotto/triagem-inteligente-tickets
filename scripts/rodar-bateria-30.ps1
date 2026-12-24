# Bateria de 30 tickets — envia um a um para o webhook do n8n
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
  @{ titulo = "Novo relatório"; descricao = "Gostaria de um relatório novo de custos por cliente para o próximo trimestre." }
)

$i = 0
foreach ($t in $Tickets) {
  $i++
  $Body = $t | ConvertTo-Json
  try {
    Invoke-RestMethod -Uri $Url -Method Post -ContentType "application/json; charset=utf-8" -Body ([System.Text.Encoding]::UTF8.GetBytes($Body)) | Out-Null
    Write-Host "$i/30 enviado: $($t.titulo)"
  } catch {
    Write-Host "$i/30 FALHOU: $($t.titulo) - $($_.Exception.Message)"
  }
  Start-Sleep -Seconds 3
}
Write-Host "Bateria concluída."
