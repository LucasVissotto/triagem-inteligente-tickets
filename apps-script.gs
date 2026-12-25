// Triagem de tickets — log de classificações + correções do analista
// doPost aceita dois tipos de payload:
//   { tipo: "log" }      -> aba "log" (compatível com o LogPlanilha atual, que não manda "tipo")
//   { tipo: "correcao" } -> aba "correcoes"

function doPost(e) {
  const dados = JSON.parse(e.postData.contents);
  const planilha = SpreadsheetApp.getActiveSpreadsheet();

  if (dados.tipo === 'correcao') {
    let aba = planilha.getSheetByName('correcoes');
    if (!aba) {
      aba = planilha.insertSheet('correcoes');
      aba.appendRow(['data', 'titulo', 'campo_corrigido', 'valor_modelo', 'valor_correto', 'observacao']);
    }
    aba.appendRow([
      new Date(),
      dados.titulo || '',
      dados.campo_corrigido || '',
      dados.valor_modelo || '',
      dados.valor_correto || '',
      dados.observacao || ''
    ]);
    return ContentService
      .createTextOutput(JSON.stringify({ ok: true, destino: 'correcoes' }))
      .setMimeType(ContentService.MimeType.JSON);
  }

  // Log padrão (comportamento atual, sem mudança de colunas)
  let aba = planilha.getSheetByName('log') || planilha.getSheets()[0];
  aba.appendRow([
    new Date(),
    dados.titulo || '',
    dados.categoria || '',
    dados.prioridade || '',
    dados.sentimento || '',
    dados.falta_informacao === true,
    typeof dados.confianca === 'number' ? dados.confianca : 0.5,
    dados.impacto || '',
    dados.prazo || '',
    dados.tom_urgente === true,
    typeof dados.score_rascunho === 'number' ? dados.score_rascunho : '',
    typeof dados.duracao_ms === 'number' ? dados.duracao_ms : '',
    typeof dados.custo_usd_estimado === 'number' ? dados.custo_usd_estimado : ''
  ]);
  return ContentService
    .createTextOutput(JSON.stringify({ ok: true, destino: 'log' }))
    .setMimeType(ContentService.MimeType.JSON);
}
