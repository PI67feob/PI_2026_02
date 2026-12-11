import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:caderno_fazenda/cli/dados_exemplo.dart';
import 'package:caderno_fazenda/cli/leitura.dart';
import 'package:caderno_fazenda/exceptions/agrogestor_exception.dart';
import 'package:caderno_fazenda/models/aplicador_fabrica.dart';
import 'package:caderno_fazenda/models/area.dart';
import 'package:caderno_fazenda/models/insumo.dart';
import 'package:caderno_fazenda/models/motivo_reaplicacao.dart';
import 'package:caderno_fazenda/models/operacao.dart';
import 'package:caderno_fazenda/notas/compras_repository.dart';
import 'package:caderno_fazenda/notas/painel/servidor_compras.dart';
import 'package:caderno_fazenda/painel_web/ativos_carbon.dart';
import 'package:caderno_fazenda/painel_web/paginas_painel.dart';
import 'package:caderno_fazenda/repositories/inicializador_banco.dart';
import 'package:caderno_fazenda/repositories/repositorios.dart';
import 'package:caderno_fazenda/services/aplicacao_service.dart';
import 'package:caderno_fazenda/services/consulta_fazenda_service.dart';
import 'package:caderno_fazenda/services/dose_informada.dart';
import 'package:caderno_fazenda/services/manutencao_service.dart';
import 'package:caderno_fazenda/services/parametros_operacionais.dart';
import 'package:caderno_fazenda/services/talhao_service.dart';

/// Servidor HTTP local para o Painel Web Rural (sem dependências externas).
class ServidorPainel {
  final ResultadoInicializacaoBanco statusBanco;
  final ParametrosOperacionais parametros;

  /// O painel de compras e notas fiscais, servido em `/compras/`.
  final ServidorCompras _compras;
  HttpServer? _servidor;

  /// Sem [compras], as compras ficam em memória (testes e demonstração).
  ServidorPainel(
    this.statusBanco, {
    ParametrosOperacionais? parametros,
    ComprasRepository? compras,
  }) : parametros =
           parametros ??
           ParametrosOperacionais(toleranciaSobredosePercentual: 10),
       _compras = ServidorCompras(compras ?? ComprasRepositoryMemoria());

  Repositorios get _repos => statusBanco.repositorios;

  /// Porta em que o servidor está ouvindo após [iniciar].
  int? get porta => _servidor?.port;

  /// Endereço local completo após [iniciar].
  String? get url =>
      _servidor == null ? null : 'http://127.0.0.1:${_servidor!.port}/';

  /// Sobe o servidor HTTP na porta informada (`0` usa porta livre automática).
  Future<void> iniciar({int porta = 8080, String? endereco}) async {
    final host = endereco ?? InternetAddress.loopbackIPv4.address;
    _servidor = await HttpServer.bind(host, porta);
    unawaited(_atender(_servidor!));
  }

  /// Encerra o servidor HTTP.
  Future<void> fechar() async {
    await _servidor?.close(force: true);
    _servidor = null;
  }

  Future<void> _atender(HttpServer servidor) async {
    await for (final req in servidor) {
      await _tratarRequisicao(req);
    }
  }

  Future<void> _tratarRequisicao(HttpRequest req) async {
    if (await tentarServirAtivoCarbon(req, req.uri.path)) {
      return;
    }
    if (req.uri.path == '/compras' || req.uri.path.startsWith('/compras/')) {
      await _compras.atender(req, prefixo: '/compras');
      return;
    }
    try {
      if (req.method == 'POST') {
        final formulario = await _lerFormulario(req);
        await _tratarPost(req, formulario);
        return;
      }

      final q = req.uri.queryParameters;
      final aba = _abaValida(q['aba']);
      final dados = await _carregarDadosTela(
        abaAtiva: aba,
        mensagemOk: q['ok'],
        mensagemErro: q['erro'],
        filtroSafra: q['safra'],
        filtroAreaId: int.tryParse(q['area_id'] ?? ''),
        filtroTalhaoId: int.tryParse(q['talhao_id'] ?? ''),
        filtroInsumoId: int.tryParse(q['insumo_id'] ?? ''),
        filtroApenasAlertas: q['alertas'] == '1',
      );
      await _enviarHtml(req, renderizarPaginaPainel(dados));
    } catch (erro) {
      await _enviarHtml(
        req,
        '<pre>Erro interno ao atender requisição: $erro</pre>',
        status: HttpStatus.internalServerError,
      );
    }
  }

  Future<void> _tratarPost(
    HttpRequest req,
    Map<String, List<String>> form,
  ) async {
    final caminho = req.uri.path;
    var abaDestino = 'aplicar';
    try {
      switch (caminho) {
        case '/acao/exemplo':
          await garantirDadosExemplo(_repos);
          await _redirecionar(
            req,
            aba: 'aplicar',
            ok: 'Dados de exemplo carregados com sucesso!',
          );

        case '/acao/aplicar':
          abaDestino = 'aplicar';
          final mensagem = await _acaoRegistrarAplicacao(form);
          await _redirecionar(req, aba: 'historico', ok: mensagem);

        case '/acao/entrada-estoque':
          abaDestino = 'estoque';
          final mensagem = await _acaoEntradaEstoque(form);
          await _redirecionar(req, aba: 'estoque', ok: mensagem);

        case '/acao/informar-dose':
          abaDestino = 'historico';
          final mensagem = await _acaoInformarDose(form);
          await _redirecionar(req, aba: 'historico', ok: mensagem);

        case '/acao/cadastro-area':
          abaDestino = 'cadastros';
          final nome = _campo(form, 'nome');
          final existente = await _repos.areas.buscarPorNome(nome);
          if (existente != null) {
            await _redirecionar(
              req,
              aba: 'cadastros',
              erro: 'Já existe a área "${existente.nome}".',
            );
            return;
          }
          final salva = await _repos.areas.salvar(Area(nome: nome));
          _repos.auditoria.registrar(
            tabela: 'area',
            chaveRegistro: '${salva.id}',
            acao: 'CADASTRO',
            resumo: 'Área ${salva.nome}',
          );
          await _redirecionar(
            req,
            aba: 'cadastros',
            ok: 'Área "${salva.nome}" cadastrada!',
          );

        case '/acao/cadastro-talhao':
          abaDestino = 'cadastros';
          final areaId = _campoInteiro(form, 'area_id', 'área');
          final hectares = _campoNumero(form, 'hectares', 'hectares');
          final talhao = await TalhaoService(_repos.areas, _repos.talhoes)
              .cadastrar(
                areaId: areaId,
                nome: _campo(form, 'nome'),
                hectares: hectares,
              );
          _repos.auditoria.registrar(
            tabela: 'talhao',
            chaveRegistro: '${talhao.id}',
            acao: 'CADASTRO',
            resumo: 'Talhão ${talhao.nome}',
          );
          await _redirecionar(
            req,
            aba: 'cadastros',
            ok: 'Talhão "${talhao.nome}" cadastrado!',
          );

        case '/acao/cadastro-insumo':
          abaDestino = 'cadastros';
          final marca = _campoOpcional(form, 'marca');
          final insumo = await _repos.insumos.salvar(
            Insumo(
              nome: _campo(form, 'nome'),
              tipo: _campo(form, 'tipo'),
              marca: marca,
            ),
          );
          _repos.auditoria.registrar(
            tabela: 'insumo',
            chaveRegistro: '${insumo.id}',
            acao: 'CADASTRO',
            resumo: 'Insumo ${insumo.nome}',
          );
          await _redirecionar(
            req,
            aba: 'cadastros',
            ok: 'Produto "${insumo.nome}" cadastrado!',
          );

        case '/acao/cadastro-aplicador':
          abaDestino = 'cadastros';
          final aplicador = criarAplicador(
            _campo(form, 'tipo'),
            modelo: _campoOpcional(form, 'modelo'),
            capacidadeMaximaL: _campoNumeroOpcional(form, 'litros', 'litros'),
            capacidadeMaximaKg: _campoNumeroOpcional(form, 'kg', 'kg'),
          );
          final salvo = await _repos.aplicadores.salvar(aplicador);
          await _redirecionar(
            req,
            aba: 'cadastros',
            ok: 'Equipamento cadastrado: ${salvo.descreverCapacidade()}',
          );

        case '/acao/cadastro-operacao':
          abaDestino = 'cadastros';
          final desc = _campo(form, 'descricao');
          final existente = await _repos.operacoes.buscarPorDescricao(desc);
          if (existente != null) {
            await _redirecionar(
              req,
              aba: 'cadastros',
              erro: 'Já existe a operação "${existente.descricao}".',
            );
            return;
          }
          final salva = await _repos.operacoes.salvar(
            Operacao(descricao: desc),
          );
          await _redirecionar(
            req,
            aba: 'cadastros',
            ok: 'Operação "${salva.descricao}" cadastrada!',
          );

        default:
          await _redirecionar(req, aba: 'aplicar');
      }
    } on AgroGestorException catch (erro) {
      await _redirecionar(req, aba: abaDestino, erro: erro.mensagem);
    } on FormatException catch (erro) {
      await _redirecionar(req, aba: abaDestino, erro: erro.message);
    }
  }

  Future<String> _acaoRegistrarAplicacao(Map<String, List<String>> form) async {
    final operacaoId = _campoInteiro(form, 'operacao_id', 'operação');
    final aplicadorId = _campoInteiro(form, 'aplicador_id', 'equipamento');
    final insumoId = _campoInteiro(form, 'insumo_id', 'produto');
    final talhaoIds = [
      for (final raw in form['talhao_ids'] ?? const <String>[])
        if (int.tryParse(raw) != null) int.parse(raw),
    ];
    if (talhaoIds.isEmpty) {
      throw const FormatException('Marque pelo menos um talhão.');
    }

    final dataTexto = _campoOpcional(form, 'data');
    final data = dataTexto == null ? DateTime.now() : DateTime.parse(dataTexto);
    final taxa = _campoNumero(form, 'taxa', 'taxa de calda');
    final dosePrevista = _campoNumero(form, 'dose_prevista', 'dose prevista');
    final doseRealizada = _campoNumeroOpcional(
      form,
      'dose_realizada',
      'dose aplicada',
    );
    final horasChuva = _campoNumeroOpcional(
      form,
      'horas_chuva',
      'horas até a chuva',
    );
    final motivoTexto = _campoOpcional(form, 'motivo');
    final motivo = motivoTexto == null
        ? null
        : MotivoReaplicacao.deCodigo(motivoTexto);
    final observacao = _campoOpcional(form, 'observacao');
    final unidade = _campo(form, 'unidade');

    final servico = AplicacaoService(
      _repos.operacoes,
      _repos.aplicadores,
      _repos.talhoes,
      _repos.insumos,
      _repos.aplicacoes,
      parametros,
    );

    final resultado = await servico.registrar(
      data: data,
      operacaoId: operacaoId,
      aplicadorId: aplicadorId,
      talhaoIds: talhaoIds,
      doses: [
        DoseInformada(
          insumoId: insumoId,
          dosePrevista: dosePrevista,
          doseRealizada: doseRealizada,
          unidade: unidade,
        ),
      ],
      taxaLitrosPorHa: taxa,
      horasAteChuva: horasChuva,
      motivoReaplicacao: motivo,
      observacao: observacao,
    );
    _repos.auditoria.registrar(
      tabela: 'aplicacao',
      chaveRegistro: '${resultado.aplicacao.id}',
      acao: 'CADASTRO',
      resumo: 'Aplicação #${resultado.aplicacao.id} via Painel Web',
    );
    return 'Aplicação #${resultado.aplicacao.id} salva com sucesso!';
  }

  Future<String> _acaoEntradaEstoque(Map<String, List<String>> form) async {
    final insumoId = _campoInteiro(form, 'insumo_id', 'produto');
    final quantidade = _campoNumero(form, 'quantidade', 'quantidade');
    final unidade = _campo(form, 'unidade');
    final obs = _campoOpcional(form, 'observacao');

    final entrada = await ConsultaFazendaService(_repos, () => parametros)
        .registrarEntradaGalpao(
          insumoId: insumoId,
          quantidade: quantidade,
          unidade: unidade,
          observacao: obs,
        );
    final medida = entrada.unidadeBase.split('/').first;
    return 'Entrada registrada no galpão: +${entrada.quantidadeBase.toStringAsFixed(2)} $medida.';
  }

  Future<String> _acaoInformarDose(Map<String, List<String>> form) async {
    final aplicacaoId = _campoInteiro(form, 'aplicacao_id', 'aplicação');
    final insumoId = _campoInteiro(form, 'insumo_id', 'produto');
    final dose = _campoNumero(form, 'dose_realizada', 'dose aplicada');
    final atual = await _repos.aplicacoes.buscarPorId(aplicacaoId);
    if (atual == null) {
      throw const FormatException('Aplicação não encontrada.');
    }
    final manutencao = ManutencaoService(
      _repos.areas,
      _repos.talhoes,
      _repos.insumos,
      _repos.aplicadores,
      _repos.operacoes,
      _repos.aplicacoes,
    );
    await manutencao.corrigirAplicacao(
      aplicacaoId,
      data: atual.data,
      observacao: atual.observacao,
      horasAteChuva: atual.horasAteChuva,
      motivoReaplicacao: atual.motivoReaplicacao,
      dosesRealizadas: {insumoId: dose},
    );
    return 'Dose aplicada da aplicação #$aplicacaoId atualizada!';
  }

  Future<DadosTelaPainel> _carregarDadosTela({
    required String abaAtiva,
    String? mensagemOk,
    String? mensagemErro,
    String? filtroSafra,
    int? filtroAreaId,
    int? filtroTalhaoId,
    int? filtroInsumoId,
    bool filtroApenasAlertas = false,
  }) async {
    final consultas = ConsultaFazendaService(_repos, () => parametros);
    final areas = await _repos.areas.listarTodos();
    final talhoes = await _repos.talhoes.listarTodos();
    final insumos = await _repos.insumos.listarTodos();
    final aplicadores = await _repos.aplicadores.listarTodos();
    final operacoes = await _repos.operacoes.listarTodos();
    final safras = await consultas.listarSafras();

    return DadosTelaPainel(
      abaAtiva: abaAtiva,
      statusBanco: statusBanco,
      parametros: parametros,
      mensagemOk: mensagemOk,
      mensagemErro: mensagemErro,
      areas: areas,
      talhoes: talhoes,
      insumos: insumos,
      aplicadores: aplicadores,
      operacoes: operacoes,
      safras: safras,
      filtroSafra: filtroSafra?.trim().isEmpty == true ? null : filtroSafra,
      filtroAreaId: filtroAreaId,
      filtroTalhaoId: filtroTalhaoId,
      filtroInsumoId: filtroInsumoId,
      filtroApenasAlertas: filtroApenasAlertas,
      estoque: abaAtiva == 'estoque'
          ? await consultas.consultarEstoque()
          : null,
      consumoTalhaoSafra: abaAtiva == 'consumo'
          ? await consultas.consultarConsumoPorTalhaoESafra(
              safra: filtroSafra,
              areaId: filtroAreaId,
            )
          : null,
      desperdicio: abaAtiva == 'desperdicio'
          ? await consultas.consultarDesperdicioDetalhado(safra: filtroSafra)
          : null,
      historico: abaAtiva == 'historico'
          ? await consultas.consultarHistorico(
              safra: filtroSafra,
              talhaoId: filtroTalhaoId,
              insumoId: filtroInsumoId,
              apenasAlertas: filtroApenasAlertas,
            )
          : null,
    );
  }

  String _abaValida(String? aba) {
    const abas = {
      'aplicar',
      'estoque',
      'consumo',
      'desperdicio',
      'historico',
      'cadastros',
    };
    return aba != null && abas.contains(aba) ? aba : 'aplicar';
  }

  Future<Map<String, List<String>>> _lerFormulario(HttpRequest req) async {
    final corpo = await utf8.decoder.bind(req).join();
    return _agruparMultiValores(corpo);
  }

  Map<String, List<String>> _agruparMultiValores(String corpo) {
    final mapa = <String, List<String>>{};
    if (corpo.isEmpty) {
      return mapa;
    }
    for (final parte in corpo.split('&')) {
      final idx = parte.indexOf('=');
      if (idx == -1) {
        continue;
      }
      final chave = Uri.decodeQueryComponent(parte.substring(0, idx));
      final valor = Uri.decodeQueryComponent(parte.substring(idx + 1));
      mapa.putIfAbsent(chave, () => []).add(valor);
    }
    return mapa;
  }

  String _campo(Map<String, List<String>> form, String nome) {
    final valor = form[nome]?.firstOrNull?.trim() ?? '';
    if (valor.isEmpty) {
      throw FormatException('Preencha o campo "$nome".');
    }
    return valor;
  }

  String? _campoOpcional(Map<String, List<String>> form, String nome) {
    final valor = form[nome]?.firstOrNull?.trim();
    return valor == null || valor.isEmpty ? null : valor;
  }

  int _campoInteiro(
    Map<String, List<String>> form,
    String nome,
    String rotulo,
  ) {
    final valor = int.tryParse(_campo(form, nome));
    if (valor == null) {
      throw FormatException('Escolha um valor válido para $rotulo.');
    }
    return valor;
  }

  double _campoNumero(
    Map<String, List<String>> form,
    String nome,
    String rotulo,
  ) {
    final valor = lerNumero(_campo(form, nome));
    if (valor == null) {
      throw FormatException('Número inválido para $rotulo (use 2,8 ou 2.8).');
    }
    return valor;
  }

  double? _campoNumeroOpcional(
    Map<String, List<String>> form,
    String nome,
    String rotulo,
  ) {
    final texto = _campoOpcional(form, nome);
    if (texto == null) {
      return null;
    }
    final valor = lerNumero(texto);
    if (valor == null) {
      throw FormatException('Número inválido para $rotulo (use 2,8 ou 2.8).');
    }
    return valor;
  }

  Future<void> _enviarHtml(
    HttpRequest req,
    String html, {
    int status = HttpStatus.ok,
  }) async {
    req.response.statusCode = status;
    req.response.headers.contentType = ContentType.html;
    req.response.write(html);
    await req.response.close();
  }

  Future<void> _redirecionar(
    HttpRequest req, {
    required String aba,
    String? ok,
    String? erro,
  }) async {
    final params = <String, String>{'aba': aba, 'ok': ?ok, 'erro': ?erro};
    final destino = Uri(path: '/', queryParameters: params);
    req.response.statusCode = HttpStatus.seeOther;
    req.response.headers.set(HttpHeaders.locationHeader, destino.toString());
    await req.response.close();
  }
}
