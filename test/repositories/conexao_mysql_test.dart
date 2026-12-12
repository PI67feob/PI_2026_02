@Tags(['mysql'])
library;

import 'dart:io';

import 'package:caderno_fazenda/repositories/configuracao_banco.dart';
import 'package:caderno_fazenda/repositories/mysql/conexao_mysql.dart';
import 'package:test/test.dart';

/// Testes da [ConexaoMysql] contra um MySQL de verdade: fila de pedidos,
/// [ConexaoMysql.usar] dentro de outro e reconexão depois que o servidor
/// derruba a conexão (como o RDS faz depois de horas parada).
///
/// Sem `DB_HOST` no ambiente, o grupo é pulado. Usa uma tabela temporária
/// (some sozinha ao fechar a conexão), então não suja o banco.
void main() {
  final temBanco = (Platform.environment['DB_HOST'] ?? '').isNotEmpty;

  group(
    'ConexaoMysql',
    skip: temBanco ? null : 'defina DB_HOST (e as outras DB_*) para rodar',
    () {
      late ConexaoMysql banco;

      setUp(() async {
        banco = await ConexaoMysql.abrir(
          ConfiguracaoBanco.doAmbiente(),
          tempoParadaMaximo: Duration.zero,
        );
      });

      tearDown(() async {
        await banco.fechar();
      });

      test('pedidos ao mesmo tempo não se misturam nas transações', () async {
        await banco.usar('criar tabela', (c) async {
          await c.execute(
            'CREATE TEMPORARY TABLE teste_fila (pedido INT, passo INT)',
          );
        });

        Future<void> pedido(int n) {
          return banco.usar('pedido $n', (c) async {
            await c.transactional((t) async {
              for (var passo = 0; passo < 5; passo++) {
                await t.execute('INSERT INTO teste_fila VALUES (:p, :s)', {
                  'p': n,
                  's': passo,
                });
                await Future<void>.delayed(Duration.zero);
              }
              if (n == 2) {
                throw StateError('pedido 2 desiste no meio');
              }
            });
          });
        }

        final resultados = await Future.wait([
          for (var n = 1; n <= 3; n++)
            pedido(n).then((_) => 'ok', onError: (Object _) => 'erro'),
        ]);
        expect(resultados, ['ok', 'erro', 'ok']);

        final linhas = await banco.usar('ler', (c) async {
          final r = await c.execute(
            'SELECT pedido, COUNT(*) AS n FROM teste_fila GROUP BY pedido '
            'ORDER BY pedido',
          );
          return [for (final l in r.rows) '${l.colAt(0)}:${l.colAt(1)}'];
        });
        // O ROLLBACK do pedido 2 não levou junto as linhas dos outros.
        expect(linhas, ['1:5', '3:5']);
      });

      test('usar dentro de usar roda na hora (não trava)', () async {
        final valor = await banco
            .usar('de fora', (c) async {
              return banco.usar('de dentro', (c2) async {
                final r = await c2.execute('SELECT 41 + 1');
                return r.rows.first.colAt(0);
              });
            })
            .timeout(const Duration(seconds: 10));
        expect(valor, '42');
      });

      test('reconecta depois que o servidor derruba a conexão', () async {
        final id = await banco.usar('meu id', (c) async {
          final r = await c.execute('SELECT CONNECTION_ID()');
          return r.rows.first.colAt(0);
        });

        final outra = await ConexaoMysql.abrir(ConfiguracaoBanco.doAmbiente());
        try {
          await outra.usar('derrubar', (c) => c.execute('KILL $id'));
        } finally {
          await outra.fechar();
        }
        await Future<void>.delayed(const Duration(milliseconds: 300));

        final novoId = await banco.usar('depois da queda', (c) async {
          final r = await c.execute('SELECT CONNECTION_ID()');
          return r.rows.first.colAt(0);
        });
        expect(novoId, isNot(id));
      });
    },
  );
}
