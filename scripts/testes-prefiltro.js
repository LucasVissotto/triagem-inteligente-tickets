// Testes do PreFiltro — rodar com: node testes-prefiltro.js
// Extrai a lógica de sinais do nó PreFiltro para validar fora do n8n.

function sinais(titulo, descricao) {
  const texto = (titulo + ' ' + descricao).toLowerCase();
  const impactoAlto = /(todos|equipe inteira|opera[çc][ãa]o parada|ningu[ée]m consegue|sistema fora|indispon[íi]vel)/.test(texto);
  const impactoMedio = /(alguns usu[áa]rios|setor|departamento|v[áa]rios)/.test(texto);
  const prazoHoje = /(hoje|agora|imediato|urgente)/.test(texto);
  const prazoCurto = /(amanh[ãa]|esta semana|at[ée] sexta)/.test(texto);
  return {
    impacto: impactoAlto ? 'alto' : (impactoMedio ? 'medio' : 'baixo'),
    prazo: prazoHoje ? 'hoje' : (prazoCurto ? 'curto' : 'sem_prazo'),
    descricao_curta: descricao.trim().length < 40
  };
}

const casos = [
  ['Sistema fora do ar', 'Ninguém consegue acessar, operação parada hoje', { impacto: 'alto', prazo: 'hoje' }],
  ['Senha expirada', 'Não consigo trocar minha senha', { impacto: 'baixo', prazo: 'sem_prazo' }],
  ['DUIMP rejeitada', 'Desembaraço amanhã, preciso resolver', { impacto: 'baixo', prazo: 'curto' }],
  ['Telas lentas', 'Alguns usuários do setor relatam lentidão', { impacto: 'medio', prazo: 'sem_prazo' }],
  ['Ajuda', 'oi', { impacto: 'baixo', prazo: 'sem_prazo', descricao_curta: true }]
];

let ok = 0;
for (const [titulo, descricao, esperado] of casos) {
  const s = sinais(titulo, descricao);
  const passou = Object.entries(esperado).every(([k, v]) => s[k] === v);
  console.log((passou ? 'PASS' : 'FAIL'), titulo, JSON.stringify(s));
  if (passou) ok++;
}
console.log(ok + '/' + casos.length + ' testes passaram');
if (ok !== casos.length) process.exit(1);
