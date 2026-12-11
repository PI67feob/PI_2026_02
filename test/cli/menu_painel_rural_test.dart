import 'package:caderno_fazenda/cli/menu_caderno.dart';
import 'package:caderno_fazenda/models/area.dart';
import 'package:caderno_fazenda/models/drone.dart';
import 'package:caderno_fazenda/models/insumo.dart';
import 'package:caderno_fazenda/models/operacao.dart';
import 'package:caderno_fazenda/models/talhao.dart';
import 'package:caderno_fazenda/repositories/repositorios.dart';
import 'package:test/test.dart';

import '../ajuda/terminal_simulado.dart';

void main() {
  test('mostra aviso de banco AWS offline ao iniciar e executa fluxo rapido + painel de 4 abas', () async {
    final repos = Repositorios.memoria(
      avisoOffline: 'Banco AWS desligado para manutenção de rotina.',
    );
    final sede = await repos.areas.salvar(Area(nome: 'Sede'));
    await repos.talhoes.salvar(
      Talhao(nome: 'Chico1', hectares: 2.8, area: sede),
    );
    await repos.insumos.salvar(Insumo(nome: 'Orkestra SC', tipo: 'Fungicida'));
    await repos.aplicadores.salvar(
      Drone(modelo: 'DJI', capacidadeMaximaL: 70, capacidadeMaximaKg: 70),
    );
    await repos.operacoes.salvar(Operacao(descricao: 'Pulverização'));

    final respostas = <String>[
      // Opcao 10: registro rapido em 3 passos (operacao e equipamento unicos sao auto-selecionados)
      '10',
      '1', // talhao Chico1
      '10', // taxa L/ha
      '1', // produto Orkestra SC
      '1', // unidade mL/ha
      '300', // dose agronoma prevista
      '345', // dose aplicada
      's', // choveu depois?
      '2', // quantas horas depois?
      's', // salvar agora?
      // Opcao 11: Painel da Fazenda (4 abas)
      '11',
      '1', // Aba 1: Estoque
      's', // anotar entrada fisica no galpao agora?
      '1', // produto Orkestra SC
      '1', // L
      '5', // 5 L
      '', // sem observacao
      '2', // Aba 2: Consumo por talhao e safra (1 safra -> sem filtro extra)
      '3', // Aba 3: Desperdicio detalhado (1 safra -> sem filtro extra)
      '4', // Aba 4: Historico completo e auditoria
      'n', // apenas alertas? nao
      '0', // voltar ao menu principal
      '0', // sair
    ];

    final terminal = TerminalSimulado(respostas);
    final menu = MenuCaderno(
      repos,
      terminal,
      agora: () => DateTime(2026, 11, 7),
      pausas: false,
    );
    await menu.executar();

    expect(terminal.respostasRestantes, 0);
    expect(terminal.saida, contains('AVISO DO BANCO AWS:'));
    expect(
      terminal.saida,
      contains('Banco AWS desligado para manutenção de rotina.'),
    );
    expect(terminal.saida, contains('ANOTAR APLICAÇÃO RÁPIDA (3 PASSOS)'));
    expect(terminal.saida, contains('Trabalho selecionado automaticamente'));
    expect(terminal.saida, contains('Equipamento selecionado automaticamente'));
    expect(terminal.saida, contains('ABA 1: ESTOQUE DE INSUMOS NO GALPÃO'));
    expect(terminal.saida, contains('ABA 2: CONSUMO POR TALHÃO E SAFRA'));
    expect(terminal.saida, contains('ABA 3: DESPERDÍCIO DETALHADO'));
    expect(
      terminal.saida,
      contains('ABA 4: HISTÓRICO DE APLICAÇÕES E AUDITORIA'),
    );
    expect(terminal.saida, contains('Safra 2026/2027'));

    final apps = await repos.aplicacoes.listarTodos();
    expect(apps, hasLength(1));
    expect(apps.single.talhoes.single.nome, 'Chico1');
    expect(repos.entradasEstoque.listar(), hasLength(1));
  });
}
