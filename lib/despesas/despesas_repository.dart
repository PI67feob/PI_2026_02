import 'dart:io';

import 'package:caderno_fazenda/despesas/modelos_despesas.dart';
import 'package:caderno_fazenda/despesas/planilha_despesas_csv.dart';
import 'package:caderno_fazenda/exceptions/persistencia_exception.dart';

/// Pasta onde as despesas ficam quando o programa roda sem banco.
const String pastaPadraoDeDespesas = 'dados/despesas';

/// Onde ficam guardados os dados da planilha de despesas.
///
/// São poucas linhas (dezenas por mês), então o repositório lê e grava tudo
/// de uma vez: o menu muda os [DadosDespesas] e manda [gravar]. Três formas,
/// trocáveis sem mexer no menu:
/// - [DespesasRepositoryMemoria]: testes e demonstração;
/// - [DespesasRepositoryArquivo]: três CSVs no computador, no formato das
///   abas da planilha (funciona sem internet);
/// - `DespesasRepositoryMysql`: as tabelas de `banco/despesas.sql`.
abstract interface class DespesasRepository {
  /// De onde vêm os dados, para mostrar na tela.
  String get origem;

  Future<DadosDespesas> carregar();

  /// Troca tudo o que está guardado por [dados].
  Future<void> gravar(DadosDespesas dados);
}

/// Despesas em memória: somem quando o programa fecha.
class DespesasRepositoryMemoria implements DespesasRepository {
  DadosDespesas _dados;

  DespesasRepositoryMemoria([DadosDespesas? dados])
    : _dados = dados ?? DadosDespesas();

  @override
  String get origem => 'memória (some ao fechar)';

  @override
  Future<DadosDespesas> carregar() async => _dados.copiar();

  @override
  Future<void> gravar(DadosDespesas dados) async {
    _dados = dados.copiar();
  }
}

/// Despesas em três CSVs numa pasta ([pastaPadraoDeDespesas]), um por aba,
/// no mesmo formato do download da planilha.
///
/// A pasta `dados/` está no `.gitignore`: são dados reais da fazenda e não
/// vão para o GitHub. Cada gravação passa por um arquivo temporário, para uma
/// queda de luz no meio não corromper o arquivo.
class DespesasRepositoryArquivo implements DespesasRepository {
  final Directory pasta;
  final DateTime Function() _agora;

  DespesasRepositoryArquivo(String caminho, {DateTime Function()? agora})
    : pasta = Directory(caminho),
      _agora = agora ?? DateTime.now;

  File get _cadastro => File('${pasta.path}/cadastro_de_contas.csv');
  File get _contas => File('${pasta.path}/contas_do_mes.csv');
  File get _pagamentos => File('${pasta.path}/pagamentos.csv');

  @override
  String get origem => 'arquivos em ${pasta.path}/';

  @override
  Future<DadosDespesas> carregar() async {
    final dados = DadosDespesas();
    for (final arquivo in [_cadastro, _contas, _pagamentos]) {
      try {
        if (!await arquivo.exists()) {
          continue;
        }
        final texto = await arquivo.readAsString();
        if (texto.trim().isEmpty) {
          continue;
        }
        final leitura = lerAbaDespesas(texto);
        dados.contas.addAll(leitura.contas);
        dados.contasDoMes.addAll(leitura.contasDoMes);
        dados.pagamentos.addAll(leitura.pagamentos);
      } on FormatException catch (erro) {
        throw PersistenciaException('ler ${arquivo.path}', causa: erro.message);
      } on FileSystemException catch (erro) {
        throw PersistenciaException('ler ${arquivo.path}', causa: erro.message);
      }
    }
    return dados;
  }

  Future<void> _escrever(File arquivo, String texto) async {
    final temporario = File('${arquivo.path}.tmp');
    await temporario.writeAsString(texto, flush: true);
    await temporario.rename(arquivo.path);
  }

  @override
  Future<void> gravar(DadosDespesas dados) async {
    final hoje = _agora();
    try {
      await pasta.create(recursive: true);
      await _escrever(_cadastro, escreverCadastro(dados));
      await _escrever(_contas, escreverContasDoMes(dados, hoje));
      await _escrever(_pagamentos, escreverPagamentos(dados, hoje));
    } on FileSystemException catch (erro) {
      throw PersistenciaException('gravar ${pasta.path}', causa: erro.message);
    }
  }
}
