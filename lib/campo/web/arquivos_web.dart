import 'dart:io';

import 'package:caderno_fazenda/campo/web/estilo_campo.dart';
import 'package:caderno_fazenda/campo/web/pagina_aprovacoes.dart';
import 'package:caderno_fazenda/campo/web/pagina_celular.dart';
import 'package:caderno_fazenda/campo/web/script_aprovacoes.dart';
import 'package:caderno_fazenda/campo/web/script_celular.dart';

/// Um arquivo da parte web (página, estilo ou script).
class ArquivoWeb {
  final String conteudo;
  final ContentType tipo;

  const ArquivoWeb(this.conteudo, this.tipo);
}

final _js = ContentType('text', 'javascript', charset: 'utf-8');
final _css = ContentType('text', 'css', charset: 'utf-8');

/// Arquivo servido no [caminho], ou null se não houver.
///
/// O visual fica todo em `estilo_campo.dart` (um CSS só), para dar para
/// trocar o desenho sem mexer na lógica das páginas.
ArquivoWeb? arquivoWeb(String caminho) {
  return switch (caminho) {
    '/' || '/index.html' => ArquivoWeb(paginaCelular, ContentType.html),
    '/aprovacoes' ||
    '/aprovacoes.html' => ArquivoWeb(paginaAprovacoes, ContentType.html),
    '/campo.css' => ArquivoWeb(estiloCampo, _css),
    '/celular.js' => ArquivoWeb(scriptCelular, _js),
    '/aprovacoes.js' => ArquivoWeb(scriptAprovacoes, _js),
    _ => null,
  };
}
