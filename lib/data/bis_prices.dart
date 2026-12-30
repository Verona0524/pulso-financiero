import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:http/http.dart' as http;

import '../models.dart';
import 'countries.dart';
import 'sdmx.dart';
import 'source_http.dart';

/// Precios de un país: variación anual (%) e índice.
typedef PriceSeries = ({List<Observation> yoy, List<Observation> index});

/// Lo que trae el archivo, por país, y su fecha de publicación.
typedef PriceFile = ({Map<String, PriceSeries> data, String version});

/// Archivo de precios al consumidor del BIS (un ZIP de menos de 1 MB).
///
/// Está en data.bis.org, un servidor distinto de la API stats.bis.org, que
/// estuvo caída en diciembre de 2026. Cambia una vez por semana o menos, así
/// que solo se descarga cuando hay una publicación nueva.
class BisPrices {
  static final uri = Uri.parse(
    'https://data.bis.org/static/bulk/WS_LONG_CPI_csv_flat.zip',
  );
  final http.Client _client;
  final Duration retryWait;
  BisPrices([http.Client? client, this.retryWait = const Duration(seconds: 1)])
    : _client = client ?? http.Client();

  /// Devuelve null si la publicación sigue siendo [known].
  Future<PriceFile?> fetch({String? known}) async {
    if (known != null) {
      final head = await sourceGet(
        _client,
        uri,
        head: true,
        retryWait: retryWait,
      );
      if (head.headers['last-modified'] == known) return null;
    }
    final res = await sourceGet(
      _client,
      uri,
      timeout: const Duration(seconds: 25),
      retryWait: retryWait,
    );
    // El archivo abierto pesa unos 18 MB: se lee fuera del hilo de la pantalla.
    final data = await compute(parsePriceZip, res.bodyBytes);
    for (final c in countries) {
      final s = data[c.code];
      if (s == null || s.yoy.isEmpty || s.index.isEmpty) {
        throw SourceException('El archivo del BIS no trae ${c.code}');
      }
    }
    return (data: data, version: res.headers['last-modified'] ?? '');
  }
}

/// Abre el ZIP y saca las series mensuales de los países de la app.
Map<String, PriceSeries> parsePriceZip(Uint8List zip) {
  final wanted = {for (final c in countries) c.code};
  final yoy = <String, List<Observation>>{};
  final index = <String, List<Observation>>{};
  List<int>? cols;
  _unzipLines(zip, (line) {
    if (cols == null) {
      // Encabezados del tipo "REF_AREA:Reference area".
      final h = [for (final c in splitCsvLine(line)) c.split(':').first];
      cols = [
        for (final n in const [
          'FREQ',
          'REF_AREA',
          'UNIT_MEASURE',
          'TIME_PERIOD',
          'OBS_VALUE',
        ])
          h.indexOf(n),
      ];
      if (cols!.contains(-1)) {
        throw const FormatException('Columnas inesperadas en el archivo');
      }
      return;
    }
    final v = splitCsvLine(line);
    String at(int i) =>
        cols![i] < v.length ? v[cols![i]].split(':').first.trim() : '';
    final cc = at(1);
    if (at(0) != 'M' || !wanted.contains(cc)) return;
    final into = switch (at(2)) {
      '771' => yoy,
      '628' => index,
      _ => null,
    };
    final d = parsePeriod(at(3));
    final x = double.tryParse(at(4));
    if (into == null || d == null || x == null || !x.isFinite) return;
    (into[cc] ??= []).add(Observation(d, x));
  });
  List<Observation> tail(List<Observation>? l, int n) {
    final s = [...?l]..sort((a, b) => a.date.compareTo(b.date));
    return s.length > n ? s.sublist(s.length - n) : s;
  }

  return {
    for (final cc in wanted)
      cc: (yoy: tail(yoy[cc], 132), index: tail(index[cc], 133)),
  };
}

/// Recorre las líneas del primer archivo de un ZIP sin abrirlo entero en
/// memoria.
void _unzipLines(Uint8List zip, void Function(String) onLine) {
  final b = ByteData.sublistView(zip);
  int u16(int o) => b.getUint16(o, Endian.little);
  int u32(int o) => b.getUint32(o, Endian.little);
  // Fin del directorio central: está al final, antes de un comentario opcional.
  var end = zip.length - 22;
  while (end >= 0 && u32(end) != 0x06054b50) {
    end--;
  }
  if (end < 0) throw const FormatException('No es un archivo ZIP');
  final dir = u32(end + 16);
  final method = u16(dir + 10);
  final size = u32(dir + 20);
  final local = u32(dir + 42);
  final start = local + 30 + u16(local + 26) + u16(local + 28);
  final body = Uint8List.sublistView(zip, start, start + size);

  final lines = const Utf8Decoder(allowMalformed: true).startChunkedConversion(
    const LineSplitter().startChunkedConversion(_LineSink(onLine)),
  );
  final sink = switch (method) {
    8 => ZLibDecoder(raw: true).startChunkedConversion(lines),
    0 => lines,
    _ => throw FormatException('Compresión $method no soportada'),
  };
  const step = 64 * 1024;
  for (var i = 0; i < body.length; i += step) {
    final to = i + step < body.length ? i + step : body.length;
    sink.add(Uint8List.sublistView(body, i, to));
  }
  sink.close();
}

class _LineSink implements Sink<String> {
  final void Function(String) onLine;
  _LineSink(this.onLine);
  @override
  void add(String line) {
    if (line.isNotEmpty) onLine(line);
  }

  @override
  void close() {}
}
