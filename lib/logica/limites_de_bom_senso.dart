/// Limites acima dos quais o programa pergunta "tem certeza?" antes de
/// gravar. Ficam juntos aqui para ser fácil de ajustar à realidade da
/// fazenda.
library;

/// Calda acima disto (L/ha) é quase sempre zero a mais: drone usa 10 a 20
/// L/ha e trator, 200 a 600 L/ha.
const double taxaCaldaMaximaComum = 1000;

/// Dose aplicada maior que esta quantidade de vezes a prevista é quase
/// sempre vírgula esquecida (300 em vez de 0,300).
const double doseVezesPrevistaMaximaComum = 10;

/// Talhão maior que isto (ha) é quase sempre vírgula esquecida (28 mil em
/// vez de 2,8).
const double hectaresMaximoComum = 500;

/// Primeiro ano aceito numa aplicação. Antes disso é erro de digitação.
const int anoMinimoAplicacao = 2000;

/// Até quantos dias no futuro uma aplicação pode ser lançada (planejada).
const int diasNoFuturoMaximoAplicacao = 366;
