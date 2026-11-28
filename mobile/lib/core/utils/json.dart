/// Petites fonctions de lecture JSON typées et tolérantes (champs facultatifs).
typedef Json = Map<String, dynamic>;

DateTime? parseDate(Object? value) => value == null ? null : DateTime.parse(value as String);

DateTime parseDateRequired(Object? value) => DateTime.parse(value as String);

double toDouble(Object? value) => value == null ? 0 : (value as num).toDouble();

int? toIntOrNull(Object? value) => value == null ? null : (value as num).toInt();

List<T> parseList<T>(Object? value, T Function(Json) fromJson) =>
    value == null ? <T>[] : (value as List).map((e) => fromJson(e as Json)).toList();

/// Retire les valeurs nulles avant envoi (les champs vides deviennent absents).
Json compact(Json map) => Map.of(map)..removeWhere((key, value) => value == null);
